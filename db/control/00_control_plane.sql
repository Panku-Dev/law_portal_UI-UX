-- =============================================================================
-- MIAKI CONTROL PLANE · its own database: miaki_control
-- -----------------------------------------------------------------------------
-- Holds ONLY: firm accounts, tenant placement (shard map), plans, billing,
-- usage TOTALS, support tickets/chats, platform status, Miaki staff, approvals
-- and the console audit log.
-- It NEVER holds firm content: no matters, clients, documents, messages, notes,
-- or counts/titles of them (DESIGN_GUIDE §6.3, CLAUDE.md rule 12).
-- No FEDERATED tables, cross-database views or replication from firm
-- databases into here. It lives on a Miaki-only cluster, never on a firm cell.
-- Target: MySQL 8.4 LTS, InnoDB, utf8mb4_0900_ai_ci, time zone UTC.
-- Conventions as in the firm database (00_platform.sql): BINARY(16) UUIDv7 ids
-- sent by the console service, DATETIME(6) in UTC, row_version bumped by the
-- application. Apply with: mysql miaki_control < 00_control_plane.sql
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

DELIMITER $$

CREATE PROCEDURE ctl_append_only(IN p_table VARCHAR(64))
  SQL SECURITY DEFINER
BEGIN
  SET @ctl_msg = CONCAT(p_table, ' is append-only');
  SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = @ctl_msg;
END$$

-- Monthly partitions for audit_event (same logic as the firm's
-- sys_ensure_month_partitions): split pmax for each missing month.
CREATE PROCEDURE ctl_ensure_month_partitions(IN p_table VARCHAR(64), IN p_from DATE, IN p_months INT)
  SQL SECURITY DEFINER
BEGIN
  DECLARE i       INT DEFAULT 0;
  DECLARE v_start DATE;
  DECLARE v_end   DATE;
  DECLARE v_top   DATETIME;

  IF NOT EXISTS (SELECT 1 FROM information_schema.PARTITIONS
                 WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = p_table AND PARTITION_NAME = 'pmax') THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Not a monthly-partitioned table';
  END IF;

  WHILE i < p_months DO
    SET v_start = DATE_ADD(DATE_FORMAT(p_from, '%Y-%m-01'), INTERVAL i MONTH);
    SET v_end   = DATE_ADD(v_start, INTERVAL 1 MONTH);
    SELECT MAX(CAST(REPLACE(PARTITION_DESCRIPTION, '''', '') AS DATETIME)) INTO v_top
    FROM information_schema.PARTITIONS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = p_table AND PARTITION_NAME <> 'pmax';
    IF v_top IS NULL OR v_end > v_top THEN
      SET @ctl_ddl = CONCAT('ALTER TABLE `', p_table, '` REORGANIZE PARTITION pmax INTO (PARTITION p',
                            DATE_FORMAT(v_start, '%Y%m'), ' VALUES LESS THAN (''', v_end, ' 00:00:00''), ',
                            'PARTITION pmax VALUES LESS THAN (MAXVALUE))');
      PREPARE st FROM @ctl_ddl;
      EXECUTE st;
      DEALLOCATE PREPARE st;
    END IF;
    SET i = i + 1;
  END WHILE;
END$$

DELIMITER ;

-- ---------------------------------------------------------------------------
-- Firms and their lifecycle
-- Onboarding → Trial → Live → Past due → Suspended → Offboarding → Closed
-- ---------------------------------------------------------------------------
CREATE TABLE firm (
  id                BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),    -- = firm_profile.firm_id inside the firm database
  firm_code         VARCHAR(64)  NOT NULL UNIQUE CHECK (REGEXP_LIKE(firm_code, '^[a-z][a-z0-9_]{1,30}$', 'c')),  -- database firm_<code>
  legal_name        VARCHAR(300) NOT NULL,
  display_name      VARCHAR(300) NOT NULL,
  country           VARCHAR(255) NOT NULL DEFAULT 'BD',
  lifecycle_status  VARCHAR(64)  NOT NULL DEFAULT 'onboarding'
                    CHECK (lifecycle_status IN ('onboarding', 'trial', 'live', 'past_due', 'suspended',
                                                'offboarding', 'closed')),
  status_changed_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  trial_ends_on     DATE,
  account_owner_id  BINARY(16),                                        -- → staff
  created_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16),
  updated_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by        BINARY(16),
  row_version       INTEGER      NOT NULL DEFAULT 1
);

CREATE TABLE firm_status_history (
  id          BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  firm_id     BINARY(16)    NOT NULL,
  from_status VARCHAR(64),
  to_status   VARCHAR(64)   NOT NULL,
  reason      VARCHAR(1000) NOT NULL,
  approval_id BINARY(16),                                              -- suspension / offboarding need Owner approval
  changed_by  BINARY(16)    NOT NULL,
  changed_at  DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (firm_id) REFERENCES firm (id)
);
CREATE TRIGGER firm_status_history_no_update BEFORE UPDATE ON firm_status_history
  FOR EACH ROW CALL ctl_append_only('firm_status_history');
CREATE TRIGGER firm_status_history_no_delete BEFORE DELETE ON firm_status_history
  FOR EACH ROW CALL ctl_append_only('firm_status_history');

-- Business contacts the firm gave Miaki (admin, billing). Not firm clients.
CREATE TABLE firm_contact (
  id         BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  firm_id    BINARY(16)   NOT NULL,
  kind       VARCHAR(64)  NOT NULL CHECK (kind IN ('first_admin', 'billing', 'technical', 'signatory')),
  full_name  VARCHAR(300) NOT NULL,
  email      VARCHAR(320) NOT NULL,
  phone      VARCHAR(40),
  active     BOOLEAN      NOT NULL DEFAULT true,
  created_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (firm_id) REFERENCES firm (id)
);
CREATE INDEX ix_firm_contact ON firm_contact (firm_id, kind);

-- Setup progress from flags only; Miaki cannot see what the firm configured.
CREATE TABLE firm_setup_flag (
  firm_id   BINARY(16)  NOT NULL,
  flag_code VARCHAR(64) NOT NULL,          -- 'branding_set', 'first_users_invited', 'matter_setup_done'
  done_at   DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (firm_id, flag_code),
  FOREIGN KEY (firm_id) REFERENCES firm (id)
);

-- ---------------------------------------------------------------------------
-- Tenant placement = the shard map. The router reads this (cached) to send a
-- request for <firm>.legalops.example to the right region, cluster and database.
-- ---------------------------------------------------------------------------
CREATE TABLE db_cluster (
  id            BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  code          VARCHAR(64)  NOT NULL UNIQUE,           -- 'bd-dhaka-pool-01', 'sg-ent-acme'
  region        VARCHAR(64)  NOT NULL,
  tier          VARCHAR(64)  NOT NULL CHECK (tier IN ('shared', 'dedicated')),
  engine        VARCHAR(64)  NOT NULL DEFAULT 'mysql-8.4', -- a cell: one MySQL cluster (primary + replicas)
  endpoint_ref  VARCHAR(255) NOT NULL,                  -- secret manager path, not a connection string
  max_tenants   INTEGER,
  status        VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draining', 'retired')),
  created_at    DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);

CREATE TABLE tenant_placement (
  firm_id            BINARY(16)   PRIMARY KEY,
  region             VARCHAR(64)  NOT NULL,              -- fixed at onboarding
  cluster_id         BINARY(16)   NOT NULL,
  database_name      VARCHAR(64)  NOT NULL,              -- firm_<code>
  storage_bucket     VARCHAR(255) NOT NULL,              -- private bucket per firm
  kms_key_ref        VARCHAR(255) NOT NULL,              -- per-firm key; destroyed at close (crypto-shred)
  portal_host        VARCHAR(255) NOT NULL UNIQUE,       -- <firm>.legalops.example
  custom_domain      VARCHAR(255) UNIQUE,
  domain_verified_at DATETIME(6),
  placement_version  INTEGER      NOT NULL DEFAULT 1,    -- bumped on a move; routers re-read
  read_only          BOOLEAN      NOT NULL DEFAULT false,-- set during a move and while suspended
  moved_at           DATETIME(6),
  updated_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  UNIQUE (cluster_id, database_name),
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (cluster_id) REFERENCES db_cluster (id)
);

-- Lock region after creation.
DELIMITER $$
CREATE TRIGGER tenant_placement_region_fixed BEFORE UPDATE ON tenant_placement FOR EACH ROW
BEGIN
  IF NOT (NEW.region <=> OLD.region) THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'The data region of a firm cannot change after creation';
  END IF;
END$$
DELIMITER ;

-- Migration orchestration across every firm database (DBA, §9.3). The one record
-- of which version a firm is on (the latest 'done' contract / expand phase).
CREATE TABLE tenant_migration (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  firm_id     BINARY(16)   NOT NULL,
  version     VARCHAR(64)  NOT NULL,
  phase       VARCHAR(255) NOT NULL CHECK (phase IN ('expand', 'backfill', 'contract')),
  status      VARCHAR(64)  NOT NULL CHECK (status IN ('pending', 'running', 'done', 'failed', 'skipped')),
  started_at  DATETIME(6),
  finished_at DATETIME(6),
  error       TEXT,
  UNIQUE (firm_id, version, phase),
  FOREIGN KEY (firm_id) REFERENCES firm (id)
);
CREATE INDEX ix_tenant_migration_status ON tenant_migration (version, status);

-- ---------------------------------------------------------------------------
-- Plans, modules, subscriptions
-- ---------------------------------------------------------------------------
CREATE TABLE plan (
  id             BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  code           VARCHAR(64)  NOT NULL,             -- 'core', 'professional', 'enterprise'
  version        INTEGER      NOT NULL DEFAULT 1,   -- existing firms keep terms until renewal
  name           VARCHAR(300) NOT NULL,
  monthly_price  DECIMAL(12,2) NOT NULL,
  currency       VARCHAR(64)  NOT NULL DEFAULT 'BDT',
  seats_included INTEGER      NOT NULL,
  storage_gb     INTEGER      NOT NULL,
  ai_credits     INTEGER      NOT NULL,
  effective_from DATE         NOT NULL,
  retired_at     DATE,
  UNIQUE (code, version)
);

CREATE TABLE plan_module (
  plan_id     BINARY(16)  NOT NULL,
  module_code VARCHAR(64) NOT NULL,                         -- 'crm_intake', 'matters', 'ai', 'knowledge', 'capacity',
  PRIMARY KEY (plan_id, module_code),  -- 'client_portal', 'compliance', 'reporting'
  FOREIGN KEY (plan_id) REFERENCES plan (id)
);

CREATE TABLE addon (
  id   BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  code VARCHAR(64)  NOT NULL UNIQUE,
  name VARCHAR(300) NOT NULL,
  unit_price  DECIMAL(12,2) NOT NULL,
  unit VARCHAR(64)  NOT NULL               -- 'seat', '10gb', '1000_ai_credits'
);

CREATE TABLE subscription (
  id          BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  firm_id     BINARY(16)  NOT NULL,
  plan_id     BINARY(16)  NOT NULL,
  staff_seats INTEGER     NOT NULL,
  starts_on   DATE        NOT NULL,
  renews_on   DATE        NOT NULL,
  ended_on    DATE,
  status      VARCHAR(64) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'scheduled', 'ended')),
  created_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16),
  active_key  TINYINT AS (IF(status = 'active', 1, NULL)) VIRTUAL,   -- one active subscription per firm
  UNIQUE KEY ux_subscription_active (firm_id, active_key),
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (plan_id) REFERENCES plan (id)
);

-- Add-ons bought with a subscription (rows, not a JSON copy of the add-on list).
CREATE TABLE subscription_addon (
  subscription_id BINARY(16)    NOT NULL,
  addon_id        BINARY(16)    NOT NULL,
  quantity        INTEGER       NOT NULL CHECK (quantity > 0),
  unit_price      DECIMAL(12,2) NOT NULL,          -- price agreed at purchase
  PRIMARY KEY (subscription_id, addon_id),
  FOREIGN KEY (subscription_id) REFERENCES subscription (id),
  FOREIGN KEY (addon_id) REFERENCES addon (id)
);

CREATE TABLE firm_module (
  firm_id     BINARY(16)  NOT NULL,
  module_code VARCHAR(64) NOT NULL,
  enabled     BOOLEAN     NOT NULL,                  -- off = hidden; the firm's data is kept
  changed_by  BINARY(16),
  changed_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (firm_id, module_code),
  FOREIGN KEY (firm_id) REFERENCES firm (id)
);

-- Usage TOTALS pushed by each firm cell (seats, storage, AI credits). No content.
CREATE TABLE usage_daily (
  firm_id       BINARY(16) NOT NULL,
  usage_date    DATE       NOT NULL,
  staff_seats   INTEGER    NOT NULL,
  portal_users  INTEGER    NOT NULL,
  storage_bytes BIGINT     NOT NULL,
  ai_credits_used DECIMAL(12,3) NOT NULL,
  PRIMARY KEY (firm_id, usage_date),
  FOREIGN KEY (firm_id) REFERENCES firm (id)
);

-- ---------------------------------------------------------------------------
-- Billing (Miaki bills the firm, never the firm's clients)
-- ---------------------------------------------------------------------------
CREATE TABLE invoice (
  id           BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  invoice_no   VARCHAR(64)  NOT NULL UNIQUE,         -- INV-2026-0132
  firm_id      BINARY(16)   NOT NULL,
  period_start DATE         NOT NULL,
  period_end   DATE         NOT NULL,
  amount       DECIMAL(12,2) NOT NULL,
  tax_amount   DECIMAL(12,2) NOT NULL DEFAULT 0,
  currency     VARCHAR(64)  NOT NULL DEFAULT 'BDT',
  status       VARCHAR(64)  NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'issued', 'paid', 'overdue', 'void')),
  issued_on    DATE,
  due_on       DATE,
  paid_on      DATE,
  firm_tax_ref VARCHAR(255),                                  -- BIN shown on the invoice
  created_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (firm_id) REFERENCES firm (id)
);
CREATE INDEX ix_invoice_firm ON invoice (firm_id, issued_on DESC);
CREATE INDEX ix_invoice_open ON invoice (due_on);

CREATE TABLE invoice_line (
  id          BINARY(16) PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  invoice_id  BINARY(16) NOT NULL,
  description TEXT       NOT NULL,
  quantity    DECIMAL(12,2) NOT NULL,
  unit_price  DECIMAL(12,2) NOT NULL,
  amount      DECIMAL(12,2) NOT NULL,
  FOREIGN KEY (invoice_id) REFERENCES invoice (id)
);

CREATE TABLE payment (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  invoice_id  BINARY(16)   NOT NULL,
  amount      DECIMAL(12,2) NOT NULL CHECK (amount > 0),
  method      VARCHAR(64)  NOT NULL CHECK (method IN ('bank_transfer', 'cheque', 'card', 'mobile_banking', 'other')),
  reference   VARCHAR(255),
  received_on DATE         NOT NULL,
  recorded_by BINARY(16)   NOT NULL,
  recorded_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (invoice_id) REFERENCES invoice (id)
);

-- Collection: reminders on due date, day 3, day 7; suspension review on day 15.
CREATE TABLE dunning_event (
  id         BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  invoice_id BINARY(16)  NOT NULL,
  kind       VARCHAR(64) NOT NULL CHECK (kind IN ('due_reminder', 'day3_reminder', 'day7_reminder', 'suspension_review')),
  sent_at    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE (invoice_id, kind),
  FOREIGN KEY (invoice_id) REFERENCES invoice (id)
);

-- ---------------------------------------------------------------------------
-- Miaki staff, roles, four-eyes approvals
-- ---------------------------------------------------------------------------
CREATE TABLE staff (
  id            BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  email         VARCHAR(320) NOT NULL,
  full_name     VARCHAR(300) NOT NULL,
  status        VARCHAR(64)  NOT NULL DEFAULT 'invited' CHECK (status IN ('invited', 'active', 'disabled')),
  sso_subject   VARCHAR(255),
  mfa_enrolled  BOOLEAN      NOT NULL DEFAULT false,   -- MFA required for every Miaki account
  password_hash VARCHAR(255),                          -- argon2id; NULL = cannot sign in with a password
  failed_logins INT          NOT NULL DEFAULT 0,       -- consecutive wrong passwords; reset on success
  locked_until  DATETIME(6),                           -- sign-in refused until then (generic error)
  last_login_at DATETIME(6),
  created_at    DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);
CREATE UNIQUE INDEX ux_staff_email ON staff (email);

-- No role can carry a "firm content" permission: there is no such permission code.
CREATE TABLE staff_role (
  staff_id   BINARY(16)  NOT NULL,
  role_code  VARCHAR(64) NOT NULL CHECK (role_code IN ('owner', 'support_lead', 'support_agent',
                                                       'onboarding_manager', 'billing', 'engineering')),
  granted_by BINARY(16),
  granted_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (staff_id, role_code),
  FOREIGN KEY (staff_id) REFERENCES staff (id)
);

ALTER TABLE firm ADD CONSTRAINT fk_firm_owner FOREIGN KEY (account_owner_id) REFERENCES staff (id);

CREATE TABLE approval (
  id            BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  request_type  VARCHAR(64)   NOT NULL CHECK (request_type IN ('suspend_firm', 'offboard_firm', 'role_change',
                                                             'send_audit_to_firm', 'extend_trial')),
  firm_id       BINARY(16),
  payload       JSON          NOT NULL DEFAULT (JSON_OBJECT()),
  reason        VARCHAR(1000) NOT NULL,
  requested_by  BINARY(16)    NOT NULL,
  requested_at  DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  status        VARCHAR(64)   NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'declined', 'cancelled')),
  decided_by    BINARY(16),
  decided_at    DATETIME(6),
  decision_note TEXT,
  CONSTRAINT ck_approval_four_eyes CHECK (decided_by IS NULL OR decided_by <> requested_by),
  CONSTRAINT ck_approval_decline_reason CHECK (status <> 'declined' OR decision_note IS NOT NULL),
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (requested_by) REFERENCES staff (id),
  FOREIGN KEY (decided_by) REFERENCES staff (id)
);
CREATE INDEX ix_approval_pending ON approval (requested_at);

-- ---------------------------------------------------------------------------
-- Support: tickets, chats, phone calls. Firm users are referenced by an opaque
-- id plus the name/email they chose to share. Attachments must be redacted.
-- ---------------------------------------------------------------------------
CREATE TABLE ticket (
  id                 BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  ticket_no          VARCHAR(64)  NOT NULL UNIQUE,     -- TCK-2045
  firm_id            BINARY(16)   NOT NULL,
  channel            VARCHAR(64)  NOT NULL CHECK (channel IN ('ticket', 'chat', 'phone')),
  priority           VARCHAR(64)  NOT NULL CHECK (priority IN ('p1', 'p2', 'p3', 'p4')),
  category           VARCHAR(64),
  subject            VARCHAR(300) NOT NULL,
  status             VARCHAR(64)  NOT NULL DEFAULT 'new'
                      CHECK (status IN ('new', 'open', 'waiting_on_firm', 'escalated', 'resolved', 'closed')),
  requester_ref      BINARY(16),                            -- firm user id (opaque to Miaki)
  requester_name     VARCHAR(300),
  requester_email    VARCHAR(255),
  assignee_id        BINARY(16),
  first_response_due DATETIME(6)  NOT NULL,            -- P1 1h, P2 4 business h, P3 1 business day, P4 3 business days
  first_responded_at DATETIME(6),
  resolved_at        DATETIME(6),
  resolution_summary TEXT,
  closed_at          DATETIME(6),                     -- 5 days after resolve
  source_chat_id     BINARY(16),
  created_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  row_version        INTEGER      NOT NULL DEFAULT 1,
  CHECK (status <> 'resolved' OR resolution_summary IS NOT NULL),
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (assignee_id) REFERENCES staff (id)
);
CREATE INDEX ix_ticket_queue ON ticket (status, priority, first_response_due);
CREATE INDEX ix_ticket_firm  ON ticket (firm_id, created_at DESC);

CREATE TABLE ticket_message (
  id          BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  ticket_id   BINARY(16)  NOT NULL,
  author_type VARCHAR(64) NOT NULL CHECK (author_type IN ('firm_user', 'staff', 'system')),
  author_ref  BINARY(16),
  body        TEXT        NOT NULL,
  is_internal BOOLEAN     NOT NULL DEFAULT false,      -- internal note, never shown to the firm
  created_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (ticket_id) REFERENCES ticket (id)
);
CREATE INDEX ix_ticket_message ON ticket_message (ticket_id, created_at);

CREATE TABLE ticket_attachment (
  id            BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  ticket_id     BINARY(16)   NOT NULL,
  storage_ref   VARCHAR(255) NOT NULL,                  -- Miaki support bucket, not the firm's
  filename      VARCHAR(255) NOT NULL,
  redaction_ack BOOLEAN      NOT NULL,                  -- firm user confirmed client details were removed
  created_at    DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CHECK (redaction_ack = TRUE),
  FOREIGN KEY (ticket_id) REFERENCES ticket (id)
);

-- Diagnostics the firm chose to share: error reference ids, never content.
CREATE TABLE ticket_diagnostic (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  ticket_id   BINARY(16)   NOT NULL,
  error_ref   VARCHAR(255) NOT NULL,
  component   VARCHAR(255),
  occurred_at DATETIME(6),
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (ticket_id) REFERENCES ticket (id)
);

CREATE TABLE ticket_escalation (
  id           BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  ticket_id    BINARY(16)   NOT NULL,
  severity     VARCHAR(64)  NOT NULL,
  what_needed  TEXT         NOT NULL,
  external_ref VARCHAR(255),                                  -- engineering issue id
  escalated_by BINARY(16)   NOT NULL,
  escalated_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (ticket_id) REFERENCES ticket (id),
  FOREIGN KEY (escalated_by) REFERENCES staff (id)
);

CREATE TABLE chat (
  id                  BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  chat_no             VARCHAR(64)  NOT NULL UNIQUE,      -- CHT-0861
  firm_id             BINARY(16)   NOT NULL,
  requester_ref       BINARY(16),
  requester_name      VARCHAR(300),
  agent_id            BINARY(16),
  status              VARCHAR(64)  NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'active', 'ended', 'converted')),
  started_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  ended_at            DATETIME(6),
  rating              SMALLINT     CHECK (rating BETWEEN 1 AND 5),
  converted_ticket_id BINARY(16),
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (agent_id) REFERENCES staff (id),
  FOREIGN KEY (converted_ticket_id) REFERENCES ticket (id)
);
CREATE INDEX ix_chat_live ON chat (status);

CREATE TABLE chat_message (
  id          BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  chat_id     BINARY(16)  NOT NULL,
  author_type VARCHAR(64) NOT NULL CHECK (author_type IN ('firm_user', 'staff', 'system')),
  author_ref  BINARY(16),
  body        TEXT        NOT NULL,
  sent_at     DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (chat_id) REFERENCES chat (id)
);
CREATE INDEX ix_chat_message ON chat_message (chat_id, sent_at);

CREATE TABLE phone_call (
  id         BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  firm_id    BINARY(16)   NOT NULL,
  caller     VARCHAR(255),
  duration_s INTEGER,
  summary    TEXT         NOT NULL,
  priority   VARCHAR(64)  CHECK (priority IN ('p1', 'p2', 'p3', 'p4')),
  outcome    VARCHAR(64),
  ticket_id  BINARY(16),
  logged_by  BINARY(16)   NOT NULL,
  logged_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (ticket_id) REFERENCES ticket (id),
  FOREIGN KEY (logged_by) REFERENCES staff (id)
);

-- ---------------------------------------------------------------------------
-- Platform status (never names a firm), maintenance, announcements
-- ---------------------------------------------------------------------------
CREATE TABLE platform_component (
  code       VARCHAR(64)  PRIMARY KEY,                  -- 'workspace', 'client_portal', 'ai', 'search', 'email'
  name       VARCHAR(300) NOT NULL,
  status     VARCHAR(64)  NOT NULL DEFAULT 'operational'
             CHECK (status IN ('operational', 'degraded', 'partial_outage', 'major_outage', 'maintenance')),
  message    TEXT,
  updated_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by BINARY(16)
);

CREATE TABLE incident (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  kind        VARCHAR(64)  NOT NULL CHECK (kind IN ('incident', 'maintenance')),
  title       VARCHAR(300) NOT NULL,
  components  JSON         NOT NULL,                 -- array of platform_component.code
  starts_at   DATETIME(6)  NOT NULL,
  ends_at     DATETIME(6),
  status      VARCHAR(64)  NOT NULL CHECK (status IN ('scheduled', 'investigating', 'monitoring', 'resolved', 'completed')),
  public_note TEXT,
  created_by  BINARY(16)   NOT NULL,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  -- maintenance is announced at least 72 hours ahead
  CHECK (kind <> 'maintenance' OR starts_at >= DATE_ADD(created_at, INTERVAL 72 HOUR)),
  CHECK (JSON_TYPE(components) = 'ARRAY'),
  FOREIGN KEY (created_by) REFERENCES staff (id)
);

CREATE TABLE announcement (
  id         BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  title      VARCHAR(300) NOT NULL,
  message    TEXT         NOT NULL,
  audience   JSON         NOT NULL DEFAULT (CAST('{"all":true}' AS JSON)),   -- by plan or region, never a single named firm in public text
  kind       VARCHAR(64)  NOT NULL CHECK (kind IN ('info', 'maintenance', 'feature', 'security')),
  publish_at DATETIME(6)  NOT NULL,
  expires_at DATETIME(6),
  created_by BINARY(16)   NOT NULL,
  created_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (created_by) REFERENCES staff (id)
);

-- Offboarding: 30 days to export inside the portal, then delete data and backups,
-- issue a deletion certificate.
CREATE TABLE offboarding (
  firm_id           BINARY(16)   PRIMARY KEY,
  started_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  export_deadline   DATE         NOT NULL,
  deletion_due      DATE         NOT NULL,
  database_dropped_at DATETIME(6),
  key_destroyed_at  DATETIME(6),                      -- crypto-shred makes backups unreadable
  certificate_ref   VARCHAR(255),
  approval_id       BINARY(16)   NOT NULL,
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (approval_id) REFERENCES approval (id)
);

-- Console audit (append-only, monthly partitions). A firm can request the
-- entries about its own account.
CREATE TABLE audit_event (
  id          BINARY(16)   NOT NULL DEFAULT (UUID_TO_BIN(UUID(), 1)),
  occurred_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  staff_id    BINARY(16),
  action      VARCHAR(100) NOT NULL,
  firm_id     BINARY(16),
  entity_type VARCHAR(64)  NOT NULL,
  entity_id   BINARY(16),
  summary     TEXT         NOT NULL,
  before_data JSON,
  after_data  JSON,
  ip          VARCHAR(45),
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE COLUMNS (occurred_at) (PARTITION pmax VALUES LESS THAN (MAXVALUE));
CREATE INDEX ix_ctl_audit_firm  ON audit_event (firm_id, occurred_at DESC);
CREATE INDEX ix_ctl_audit_staff ON audit_event (staff_id, occurred_at DESC);
CREATE TRIGGER audit_event_no_update BEFORE UPDATE ON audit_event
  FOR EACH ROW CALL ctl_append_only('audit_event');
CREATE TRIGGER audit_event_no_delete BEFORE DELETE ON audit_event
  FOR EACH ROW CALL ctl_append_only('audit_event');

-- ---------------------------------------------------------------------------
-- Provisioning jobs (executed asynchronously by the separate provisioner
-- worker, the only process holding MySQL admin credentials).
-- ---------------------------------------------------------------------------
CREATE TABLE provision_job (
  id           BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  firm_id      BINARY(16)    NOT NULL,
  kind         VARCHAR(64)   NOT NULL CHECK (kind IN ('create_firm')),
  status       VARCHAR(64)   NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'running', 'done', 'failed')),
  steps_done   JSON          NOT NULL DEFAULT (JSON_ARRAY()),          -- names of finished steps, so a retry resumes safely
  attempts     INTEGER       NOT NULL DEFAULT 0,
  last_error   VARCHAR(1000),                                          -- short safe summary; never secrets
  requested_by BINARY(16)    NOT NULL,
  created_at   DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  started_at   DATETIME(6),
  finished_at  DATETIME(6),
  active_key   TINYINT AS (IF(status IN ('pending', 'running'), 1, NULL)) VIRTUAL,   -- one active job per firm and kind
  UNIQUE KEY ux_provision_job_active (firm_id, kind, active_key),
  FOREIGN KEY (firm_id) REFERENCES firm (id),
  FOREIGN KEY (requested_by) REFERENCES staff (id)
);
CREATE INDEX ix_provision_job_queue ON provision_job (status, created_at);
