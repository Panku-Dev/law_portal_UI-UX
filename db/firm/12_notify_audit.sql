-- =============================================================================
-- FIRM DATABASE · 12 · Notifications and business audit (shared capabilities)
-- Both are high-volume and time-ordered → monthly range partitions.
-- Old partitions are sealed, exported to cold storage and dropped by the
-- retention job (never row-by-row DELETE). Requirements: FR-112..119,
-- NFR-015, SEC-004, SEC-013, ERR-009.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE ntf_notification (
  id             BINARY(16)   NOT NULL DEFAULT (UUID_TO_BIN(UUID(), 1)),
  created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  event_type     VARCHAR(100) NOT NULL,                     -- trigger: 'hearing.rescheduled', 'document.uploaded'
  recipient_id   BINARY(16)   NOT NULL,                     -- staff or portal user
  audience       VARCHAR(64)  NOT NULL CHECK (audience IN ('staff', 'client')),
  channel        VARCHAR(64)  NOT NULL CHECK (channel IN ('in_app', 'email')),
  severity       VARCHAR(64)  NOT NULL DEFAULT 'normal' CHECK (severity IN ('normal', 'critical')),
  title          VARCHAR(300) NOT NULL,                     -- never contains restricted titles for others (SEC-AUTH-010)
  body           TEXT,
  linked_type    VARCHAR(64),
  linked_id      BINARY(16),
  status         VARCHAR(64)  NOT NULL DEFAULT 'queued'
                 CHECK (status IN ('queued', 'sent', 'failed', 'read', 'acknowledged', 'cancelled')),
  scheduled_for  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  sent_at        DATETIME(6),
  read_at        DATETIME(6),
  acked_at       DATETIME(6),                              -- critical alerts stay until acknowledged
  attempts       SMALLINT     NOT NULL DEFAULT 0,
  failure_reason TEXT,
  dedupe_key     VARCHAR(255),
  PRIMARY KEY (id, created_at),
  CHECK (status <> 'acknowledged' OR acked_at IS NOT NULL)
) PARTITION BY RANGE COLUMNS (created_at) (PARTITION pmax VALUES LESS THAN (MAXVALUE));
CREATE INDEX ix_ntf_inbox     ON ntf_notification (recipient_id, created_at DESC);
CREATE INDEX ix_ntf_unacked   ON ntf_notification (recipient_id, severity, acked_at);   -- critical alerts not yet acknowledged
CREATE INDEX ix_ntf_queue     ON ntf_notification (status, scheduled_for);   -- sender queue
CREATE INDEX ix_ntf_dedupe    ON ntf_notification (dedupe_key, created_at);

-- User preferences within firm policy (FR-072). Legal notices and hearing dates
-- always go by email too: enforced by the notification service from cfg_setting.
CREATE TABLE ntf_preference (
  user_id    BINARY(16)   NOT NULL,
  event_type VARCHAR(100) NOT NULL,                         -- '*' for the default
  channel    VARCHAR(64)  NOT NULL CHECK (channel IN ('in_app', 'email')),
  enabled    BOOLEAN      NOT NULL,
  updated_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (user_id, event_type, channel)
);

-- ---------------------------------------------------------------------------
-- Business audit and matter timeline (FR-016, FR-117..119). Append-only to
-- every database role except the retention job (which drops whole partitions).
-- The Matter · Activity tab reads this table filtered by matter_id.
-- ---------------------------------------------------------------------------
CREATE TABLE aud_event (
  id           BINARY(16)    NOT NULL DEFAULT (UUID_TO_BIN(UUID(), 1)),
  occurred_at  DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  category     VARCHAR(64)   NOT NULL CHECK (category IN ('security', 'access', 'sharing', 'ai', 'config',
                                                        'business', 'timeline', 'export')),
  action       VARCHAR(100)  NOT NULL,                       -- 'matter.status_changed', 'document.visibility_changed'
  actor_type   VARCHAR(64)   NOT NULL CHECK (actor_type IN ('staff', 'client', 'external', 'system', 'ai')),
  actor_id     BINARY(16),
  actor_name   VARCHAR(300),                                       -- snapshot; survives user archive
  entity_type  VARCHAR(64)   NOT NULL,
  entity_id    BINARY(16),
  matter_id    BINARY(16),                                       -- denormalised for the matter timeline
  client_id    BINARY(16),
  summary      TEXT          NOT NULL,                       -- human sentence shown in Activity
  before_data  JSON,
  after_data   JSON,
  reason       VARCHAR(1000),
  is_milestone BOOLEAN       NOT NULL DEFAULT false,
  request_id   VARCHAR(255),
  ip           VARCHAR(45),
  user_agent   TEXT,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE COLUMNS (occurred_at) (PARTITION pmax VALUES LESS THAN (MAXVALUE));
CREATE INDEX ix_aud_matter ON aud_event (matter_id, occurred_at DESC);
CREATE INDEX ix_aud_entity ON aud_event (entity_type, entity_id, occurred_at DESC);
CREATE INDEX ix_aud_actor  ON aud_event (actor_id, occurred_at DESC);
CREATE INDEX ix_aud_cat    ON aud_event (category, occurred_at DESC);
CREATE TRIGGER aud_event_no_update BEFORE UPDATE ON aud_event FOR EACH ROW CALL sys_append_only('aud_event');
CREATE TRIGGER aud_event_no_delete BEFORE DELETE ON aud_event FOR EACH ROW CALL sys_append_only('aud_event');

-- Tamper evidence: when a month closes the maintenance job writes a digest of
-- the partition here (row count + sha256 of ordered rows). Re-computing and
-- comparing proves nobody altered closed months.
CREATE TABLE aud_partition_seal (
  partition_name VARCHAR(300) PRIMARY KEY,
  period_start   DATE         NOT NULL,
  row_count      BIGINT       NOT NULL,
  digest_sha256  VARCHAR(255) NOT NULL,
  sealed_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  exported_ref   VARCHAR(255),                                     -- cold-storage object once exported
  dropped_at     DATETIME(6)
);
