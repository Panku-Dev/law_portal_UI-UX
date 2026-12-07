-- =============================================================================
-- FIRM DATABASE · 11 · Compliance, renewals and obligations (module M7)
-- "Due soon" and "Overdue" are derived from due_date (rpt_v_obligation_state),
-- never stored, so they are always correct.
-- Requirements: FR-073..084, FAQ Q101..Q108.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE cmp_obligation (
  id                    BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  obligation_no         VARCHAR(64)   NOT NULL UNIQUE,       -- OB-2026-0031
  client_id             BINARY(16)    NOT NULL,              -- → crm_client (soft)
  matter_id             BINARY(16),                              -- → mat_matter (soft), optional
  obligation_type       VARCHAR(64)   NOT NULL,              -- cfg_code 'obligation_type'
  title                 VARCHAR(300)  NOT NULL,
  authority             VARCHAR(255),                              -- RJSC, City Corporation, DIFE, ...
  due_date              DATE          NOT NULL,
  expiry_date           DATE,
  recurrence            VARCHAR(255),                              -- iCal RRULE, e.g. 'FREQ=YEARLY;INTERVAL=1'
  auto_next_cycle       BOOLEAN       NOT NULL DEFAULT true, -- FR-079, FR-084
  owner_id              BINARY(16)    NOT NULL,
  risk                  VARCHAR(255)  NOT NULL DEFAULT 'medium' CHECK (risk IN ('low', 'medium', 'high')),
  status                VARCHAR(64)   NOT NULL DEFAULT 'open'
                        CHECK (status IN ('open', 'awaiting_client', 'in_progress', 'completed', 'cancelled')),
  visibility            VARCHAR(64)   NOT NULL DEFAULT 'internal'
                        CHECK (visibility IN ('internal', 'client_visible', 'restricted')),
  checklist_template_id BINARY(16),                              -- → tpl_template_version (soft)
  completed_at          DATETIME(6),
  completed_by          BINARY(16),
  evidence_document_id  BINARY(16),                              -- → doc_document (soft) (FR-078)
  verified_by           BINARY(16),
  verified_at           DATETIME(6),
  previous_id           BINARY(16),   -- recurrence chain
  cancelled_reason      VARCHAR(1000),
  cancelled_at          DATETIME(6),
  reopened_at           DATETIME(6),
  attrs                 JSON          NOT NULL DEFAULT (JSON_OBJECT()),
  created_at            DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by            BINARY(16),
  updated_at            DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by            BINARY(16),
  row_version           INTEGER       NOT NULL DEFAULT 1,
  archived_at           DATETIME(6),
  archived_by           BINARY(16),
  archive_reason        VARCHAR(1000),
  CHECK (status <> 'completed' OR (completed_at IS NOT NULL AND evidence_document_id IS NOT NULL)),
  CHECK (status <> 'cancelled' OR cancelled_reason IS NOT NULL),
  FOREIGN KEY (previous_id) REFERENCES cmp_obligation (id)
);
CREATE INDEX ix_cmp_open_due   ON cmp_obligation (status, due_date);   -- due soon / overdue
CREATE INDEX ix_cmp_client     ON cmp_obligation (client_id, due_date);
CREATE INDEX ix_cmp_owner      ON cmp_obligation (owner_id, status);
CREATE INDEX ix_cmp_type_risk  ON cmp_obligation (obligation_type, risk);
CREATE UNIQUE INDEX ux_cmp_next_cycle ON cmp_obligation (previous_id);   -- one next cycle (NULLs never collide)
CREATE TRIGGER cmp_obligation_no_delete BEFORE DELETE ON cmp_obligation FOR EACH ROW CALL sys_forbid_delete('cmp_obligation');

-- Scheduled reminders generated from cfg_alert_rule offsets (T-90 … T-1).
-- Rebuilt when the due date, owner or rule changes.
CREATE TABLE cmp_reminder (
  id            BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  obligation_id BINARY(16)  NOT NULL,
  rule_id       BINARY(16),                                      -- → cfg_alert_rule (soft)
  offset_days   INTEGER     NOT NULL,
  fire_on       DATE        NOT NULL,
  audience      VARCHAR(64) NOT NULL DEFAULT 'internal' CHECK (audience IN ('internal', 'client')),
  status        VARCHAR(64) NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'sent', 'skipped', 'cancelled')),
  sent_at       DATETIME(6),
  UNIQUE (obligation_id, offset_days, audience),
  FOREIGN KEY (obligation_id) REFERENCES cmp_obligation (id)
);
CREATE INDEX ix_cmp_reminder_due ON cmp_reminder (fire_on);

CREATE TABLE cmp_escalation (
  id              BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  obligation_id   BINARY(16)  NOT NULL,
  rule_id         BINARY(16),
  level           SMALLINT    NOT NULL DEFAULT 1,
  escalated_to    BINARY(16)  NOT NULL,
  escalated_at    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  acknowledged_at DATETIME(6),
  acknowledged_by BINARY(16),
  FOREIGN KEY (obligation_id) REFERENCES cmp_obligation (id)
);
CREATE INDEX ix_cmp_escalation ON cmp_escalation (obligation_id, level);
