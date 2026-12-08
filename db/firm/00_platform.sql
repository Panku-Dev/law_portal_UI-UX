-- =============================================================================
-- FIRM DATABASE · 00 · Platform kernel (shared by every module)
-- -----------------------------------------------------------------------------
-- Target: MySQL 8.4 LTS, InnoDB, utf8mb4. One DATABASE per law firm (tenant),
-- e.g. firm_acme. Every file in db/firm/ is applied, in order, to each firm
-- database by that firm's owner account, so it becomes the DEFINER of every
-- view, routine and trigger (db/roles/apply.sh bootstrap creates the account):
--
--   mysql -u firm_acme_owner -p firm_acme < db/firm/00_platform.sql   ... and so on
--
-- Server settings the platform needs (my.cnf / parameter group):
--   default_time_zone = '+00:00'          all DATETIME values are UTC
--   log_bin_trust_function_creators = 1   the owner account creates functions and triggers
--   activate_all_roles_on_login = OFF     services must SET ROLE explicitly
--
-- Conventions (see docs/database/DATABASE_DESIGN.md §5):
--   * Table prefix = module (iam_, cfg_, crm_, int_, mat_, tsk_, cal_, doc_, ai_,
--     kn_, cap_, ptl_, msg_, cmp_, ntf_, aud_, acl_, sys_).
--   * Hard FOREIGN KEYs only inside a module. References to another module are
--     "soft": an indexed BINARY(16) column, validated by the app and by the
--     nightly orphan check (sys_orphan_check). Modules stay separable.
--   * Ids: BINARY(16). The application sends UUIDv7 (time-ordered, shard-safe);
--     the column default UUID_TO_BIN(UUID(), 1) is a time-ordered fallback for
--     SQL-only inserts (seed). Convert at the edge with UUID_TO_BIN(?) and
--     BIN_TO_UUID(col), WITHOUT the swap flag: v7 is already time-ordered.
--   * Human numbers (MTR-2026-0142) come from sys_next_ref(), never AUTO_INCREMENT.
--   * Timestamps: DATETIME(6) in UTC; display in firm_profile.timezone.
--   * updated_at maintains itself (ON UPDATE). row_version is optimistic locking
--     (NFR-019): the app writes  SET ..., row_version = row_version + 1
--     WHERE id = ? AND row_version = ?  and treats 0 rows as a conflict (ERR-008).
--   * No hard delete on business records (SRS FR-024): archive columns, no
--     DELETE grant, and a BEFORE DELETE trigger as a second wall.
--   * Platform-fixed states use CHECK; firm vocabulary lives in cfg_code.
--   * Partial indexes do not exist in MySQL: a VIRTUAL column that is 1 when the
--     rule applies and NULL otherwise goes into the UNIQUE index (NULLs never collide).
--   * Session context, set by the API on its pooled connection per request:
--       @app_user_id, @app_client_id, @app_session_id (BINARY(16)),
--       @app_session_token_hash (portal: SHA-256 hex of the session cookie),
--       @app_change_reason (reason for a matter status change),
--       @app_request_id, @app_retention_run ('on' only inside a retention run).
--     Guard triggers trust @app_user_id as "the signed-in user": only the
--     service sets it, after authenticating the request.
--     The pool must RESET CONNECTION when a connection is returned.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

DELIMITER $$

-- Block hard deletes (FR-024). Only an approved retention run sets
-- @app_retention_run = 'on'; the missing DELETE grant is the first wall.
CREATE PROCEDURE sys_forbid_delete(IN p_table VARCHAR(64))
  SQL SECURITY DEFINER
BEGIN
  IF COALESCE(@app_retention_run, '') <> 'on' THEN
    SET @sys_msg = CONCAT('Hard delete is not allowed on ', p_table, '; archive the record instead (SRS FR-024)');
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = @sys_msg;
  END IF;
END$$

-- Append-only tables (audit, status history, access logs) (FR-118).
CREATE PROCEDURE sys_append_only(IN p_table VARCHAR(64))
  SQL SECURITY DEFINER
BEGIN
  SET @sys_msg = CONCAT(p_table, ' is append-only; record a correcting event instead');
  SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = @sys_msg;
END$$

-- UUIDv7 (RFC 9562) for ids generated inside the database (portal procedures).
CREATE FUNCTION sys_uuid_v7() RETURNS BINARY(16)
  NOT DETERMINISTIC NO SQL
BEGIN
  DECLARE v_ms BIGINT UNSIGNED DEFAULT FLOOR(UNIX_TIMESTAMP(NOW(3)) * 1000);
  DECLARE v_r  BINARY(10)      DEFAULT RANDOM_BYTES(10);
  RETURN CONCAT(UNHEX(LPAD(HEX(v_ms), 12, '0')),
                CHAR(0x70 | (ASCII(SUBSTRING(v_r, 1, 1)) & 0x0F)),     -- version 7
                SUBSTRING(v_r, 2, 1),
                CHAR(0x80 | (ASCII(SUBSTRING(v_r, 3, 1)) & 0x3F)),     -- variant
                SUBSTRING(v_r, 4, 7));
END$$

DELIMITER ;

-- ---------------------------------------------------------------------------
-- Human-readable reference numbers, per firm: MTR-2026-0142, INT-2026-0388,
-- CL-0412. Gap-free inside a committed transaction; shard-safe because the
-- counter lives inside the firm database.
-- ---------------------------------------------------------------------------
CREATE TABLE sys_counter (
  scope      VARCHAR(64) NOT NULL,              -- 'MTR', 'INT', 'CL', 'CA', 'OB', 'KN'
  period     VARCHAR(64) NOT NULL DEFAULT '',   -- '2026' for yearly numbering, '' for running
  last_no    INTEGER     NOT NULL DEFAULT 0,
  PRIMARY KEY (scope, period)
);

DELIMITER $$

-- SELECT sys_next_ref('MTR', '2026', 4)  ->  'MTR-2026-0142'
CREATE FUNCTION sys_next_ref(p_scope VARCHAR(64), p_period VARCHAR(64), p_width INT) RETURNS VARCHAR(100)
  NOT DETERMINISTIC MODIFIES SQL DATA
BEGIN
  DECLARE v INT;
  INSERT INTO sys_counter (scope, period, last_no) VALUES (p_scope, p_period, 1)
  ON DUPLICATE KEY UPDATE last_no = last_no + 1;
  SELECT last_no INTO v FROM sys_counter WHERE scope = p_scope AND period = p_period;
  RETURN CONCAT(p_scope, IF(p_period <> '', CONCAT('-', p_period), ''), '-', LPAD(v, p_width, '0'));
END$$

-- ---------------------------------------------------------------------------
-- Monthly range partitions for high-volume, time-ordered tables. Each such
-- table is created with one catch-all partition `pmax` (MAXVALUE); this splits
-- pmax so that the months from p_from for p_months exist (pYYYYMM). Run monthly,
-- 3 months ahead, as the owner. Alert if pmax ever holds rows: a split copies them.
-- Rows older than the first monthly partition fall into that partition.
-- ---------------------------------------------------------------------------
CREATE PROCEDURE sys_ensure_month_partitions(IN p_table VARCHAR(64), IN p_from DATE, IN p_months INT)
  SQL SECURITY DEFINER
BEGIN
  DECLARE i       INT DEFAULT 0;
  DECLARE v_start DATE;
  DECLARE v_end   DATE;
  DECLARE v_top   DATETIME;

  IF NOT EXISTS (SELECT 1 FROM information_schema.PARTITIONS
                 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = p_table AND PARTITION_NAME = 'pmax') THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Not a monthly-partitioned table of this firm';
  END IF;

  WHILE i < p_months DO
    SET v_start = DATE_ADD(DATE_FORMAT(p_from, '%Y-%m-01'), INTERVAL i MONTH);
    SET v_end   = DATE_ADD(v_start, INTERVAL 1 MONTH);
    SELECT MAX(CAST(REPLACE(PARTITION_DESCRIPTION, '''', '') AS DATETIME)) INTO v_top
    FROM information_schema.PARTITIONS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = p_table AND PARTITION_NAME <> 'pmax';
    IF v_top IS NULL OR v_end > v_top THEN
      SET @sys_ddl = CONCAT('ALTER TABLE `', p_table, '` REORGANIZE PARTITION pmax INTO (PARTITION p',
                            DATE_FORMAT(v_start, '%Y%m'), ' VALUES LESS THAN (''', v_end, ' 00:00:00''), ',
                            'PARTITION pmax VALUES LESS THAN (MAXVALUE))');
      PREPARE st FROM @sys_ddl;
      EXECUTE st;
      DEALLOCATE PREPARE st;
    END IF;
    SET i = i + 1;
  END WHILE;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------------
-- Transactional outbox: every module writes its domain events here in the same
-- transaction as the change. Consumers: notifications, search index, audit
-- enrichment, reporting, usage metering. This is the main decoupling seam.
-- ---------------------------------------------------------------------------
CREATE TABLE sys_outbox (
  id             BINARY(16)   NOT NULL DEFAULT (UUID_TO_BIN(UUID(), 1)),
  created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  module         VARCHAR(100) NOT NULL,             -- 'matter', 'document', ...
  aggregate_type VARCHAR(100) NOT NULL,             -- 'matter'
  aggregate_id   BINARY(16)   NOT NULL,
  event_type     VARCHAR(100) NOT NULL,             -- 'matter.status_changed'
  event_version  SMALLINT     NOT NULL DEFAULT 1,   -- payload contract version
  payload        JSON         NOT NULL,
  actor_id       BINARY(16),
  request_id     VARCHAR(255),
  published_at   DATETIME(6),
  attempts       SMALLINT     NOT NULL DEFAULT 0,
  last_error     TEXT,
  PRIMARY KEY (id, created_at)
) PARTITION BY RANGE COLUMNS (created_at) (PARTITION pmax VALUES LESS THAN (MAXVALUE));

CREATE INDEX ix_sys_outbox_pending ON sys_outbox (published_at, created_at);   -- relay reads WHERE published_at IS NULL
CREATE INDEX ix_sys_outbox_aggregate ON sys_outbox (aggregate_type, aggregate_id);

-- Idempotent writes for retries and imports (NFR-010, ERR-003, ERR-007).
CREATE TABLE sys_idempotency (
  idem_key     VARCHAR(255) PRIMARY KEY,
  actor_id     BINARY(16),
  request_hash VARCHAR(255) NOT NULL,
  status_code  INTEGER,
  response     JSON,
  created_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  expires_at   DATETIME(6)  NOT NULL
);
CREATE INDEX ix_sys_idempotency_expiry ON sys_idempotency (expires_at);

-- ---------------------------------------------------------------------------
-- Generic links between records of any module (loose coupling).
-- Examples: knowledge item ↔ matter ("Link to current matter"), intake ↔ intake
-- ("possible duplicate"), intake ↔ past matter ("used as reference").
-- ---------------------------------------------------------------------------
CREATE TABLE record_link (
  id              BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  from_type       VARCHAR(64)   NOT NULL,   -- context registry type: 'matter', 'intake', 'knowledge_item', ...
  from_id         BINARY(16)    NOT NULL,
  to_type         VARCHAR(64)   NOT NULL,
  to_id           BINARY(16),                   -- null when the target is outside the platform
  to_external_ref VARCHAR(255),                   -- e.g. a published judgment citation '73 DLR (HCD) 214'
  link_type       VARCHAR(64)   NOT NULL,   -- 'knowledge_reference', 'possible_duplicate', 'used_as_reference', 'related'
  reason          VARCHAR(1000),
  origin          VARCHAR(64)   NOT NULL DEFAULT 'user' CHECK (origin IN ('user', 'ai', 'system')),
  created_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by      BINARY(16),
  removed_at      DATETIME(6),
  removed_by      BINARY(16),
  remove_reason   VARCHAR(1000),
  live_key        TINYINT       AS (IF(removed_at IS NULL AND to_id IS NOT NULL, 1, NULL)) VIRTUAL,
  CHECK (to_id IS NOT NULL OR to_external_ref IS NOT NULL)
);
CREATE UNIQUE INDEX ux_record_link_active ON record_link (from_type, from_id, to_type, to_id, link_type, live_key);
CREATE INDEX ix_record_link_from ON record_link (from_type, from_id);
CREATE INDEX ix_record_link_to   ON record_link (to_type, to_id);

-- ---------------------------------------------------------------------------
-- Generic notes (SRS "Note"): matter internal notes, client relationship notes,
-- hearing notes. Internal notes can never be client visible (FR-019).
-- ---------------------------------------------------------------------------
CREATE TABLE note (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  context_type     VARCHAR(64)   NOT NULL,   -- 'matter', 'client', 'intake', 'obligation', 'event'
  context_id       BINARY(16)    NOT NULL,
  matter_id        BINARY(16),                   -- → mat_matter (soft), denormalised for scoping
  client_id        BINARY(16),                   -- → crm_client (soft), denormalised for scoping
  note_type        VARCHAR(64)   NOT NULL DEFAULT 'internal'
                   CHECK (note_type IN ('internal', 'relationship', 'hearing', 'research')),
  visibility_scope VARCHAR(64)   NOT NULL DEFAULT 'matter_team'
                   CHECK (visibility_scope IN ('matter_team', 'lead_and_partners', 'partner_only',
                                               'me_only', 'team', 'client_visible')),
  body_html        TEXT          NOT NULL,
  body_text        TEXT,                   -- plain text for search
  ai_origin        BOOLEAN       NOT NULL DEFAULT false,  -- AI suggestion: "verify before use"
  ai_job_id        BINARY(16),                   -- → ai_job (soft)
  verified_at      DATETIME(6),
  verified_by      BINARY(16),
  source_link      JSON,
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  archived_at      DATETIME(6),
  archived_by      BINARY(16),
  archive_reason   VARCHAR(1000),
  CONSTRAINT ck_note_internal_never_client CHECK (note_type <> 'internal' OR visibility_scope <> 'client_visible')
);
CREATE INDEX ix_note_context ON note (context_type, context_id, created_at DESC);
CREATE INDEX ix_note_matter  ON note (matter_id);
CREATE INDEX ix_note_client  ON note (client_id);
CREATE TRIGGER note_no_delete BEFORE DELETE ON note FOR EACH ROW CALL sys_forbid_delete('note');

-- ---------------------------------------------------------------------------
-- Generic checklist items: closing checklist, hearing preparation, obligation
-- renewal checklist, client action checklist, intake verification.
-- ---------------------------------------------------------------------------
CREATE TABLE chk_item (
  id                   BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  context_type         VARCHAR(64)  NOT NULL,
  context_id           BINARY(16)   NOT NULL,
  checklist_code       VARCHAR(64)  NOT NULL,   -- 'closing', 'hearing_prep', 'obligation', 'client_action', 'intake_verify'
  template_version_id  BINARY(16),                   -- → tpl_template_version (soft)
  label                VARCHAR(300) NOT NULL,
  is_required          BOOLEAN      NOT NULL DEFAULT true,
  sort                 SMALLINT     NOT NULL DEFAULT 0,
  status               VARCHAR(64)  NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'done', 'not_applicable')),
  done_at              DATETIME(6),
  done_by              BINARY(16),
  evidence_document_id BINARY(16),                   -- → doc_document (soft)
  note                 TEXT,
  created_at           DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by           BINARY(16),
  updated_at           DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by           BINARY(16),
  row_version          INTEGER      NOT NULL DEFAULT 1
);
CREATE INDEX ix_chk_item_context ON chk_item (context_type, context_id, checklist_code, sort);
