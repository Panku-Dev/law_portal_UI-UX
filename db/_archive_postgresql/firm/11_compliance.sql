-- =============================================================================
-- FIRM SCHEMA · 11 · Compliance, renewals and obligations (module M7)
-- "Due soon" and "Overdue" are derived from due_date (rpt_v_obligation_state),
-- never stored, so they are always correct.
-- Requirements: FR-073..084, FAQ Q101..Q108.
-- =============================================================================

CREATE TABLE cmp_obligation (
  id                    uuid        PRIMARY KEY DEFAULT uuidv7(),
  obligation_no         text        NOT NULL UNIQUE,       -- OB-2026-0031
  client_id             uuid        NOT NULL,              -- → crm_client (soft)
  matter_id             uuid,                              -- → mat_matter (soft), optional
  obligation_type       text        NOT NULL,              -- cfg_code 'obligation_type'
  title                 text        NOT NULL,
  authority             text,                              -- RJSC, City Corporation, DIFE, ...
  due_date              date        NOT NULL,
  expiry_date           date,
  recurrence            text,                              -- iCal RRULE, e.g. 'FREQ=YEARLY;INTERVAL=1'
  auto_next_cycle       boolean     NOT NULL DEFAULT true, -- FR-079, FR-084
  owner_id              uuid        NOT NULL,
  risk                  text        NOT NULL DEFAULT 'medium' CHECK (risk IN ('low', 'medium', 'high')),
  status                text        NOT NULL DEFAULT 'open'
                        CHECK (status IN ('open', 'awaiting_client', 'in_progress', 'completed', 'cancelled')),
  client_visible        boolean     NOT NULL DEFAULT false,
  checklist_template_id uuid,                              -- → tpl_template_version (soft)
  completed_at          timestamptz,
  completed_by          uuid,
  evidence_document_id  uuid,                              -- → doc_document (soft) (FR-078)
  verified_by           uuid,
  verified_at           timestamptz,
  previous_id           uuid        REFERENCES cmp_obligation (id),   -- recurrence chain
  cancelled_reason      text,
  cancelled_at          timestamptz,
  reopened_at           timestamptz,
  attrs                 jsonb       NOT NULL DEFAULT '{}',
  created_at            timestamptz NOT NULL DEFAULT now(),
  created_by            uuid,
  updated_at            timestamptz NOT NULL DEFAULT now(),
  updated_by            uuid,
  row_version           integer     NOT NULL DEFAULT 1,
  archived_at           timestamptz,
  archived_by           uuid,
  archive_reason        text,
  CHECK (status <> 'completed' OR (completed_at IS NOT NULL AND evidence_document_id IS NOT NULL)),
  CHECK (status <> 'cancelled' OR cancelled_reason IS NOT NULL)
);
CREATE INDEX ix_cmp_open_due   ON cmp_obligation (due_date) WHERE status NOT IN ('completed', 'cancelled');
CREATE INDEX ix_cmp_client     ON cmp_obligation (client_id, due_date);
CREATE INDEX ix_cmp_owner      ON cmp_obligation (owner_id, status);
CREATE INDEX ix_cmp_type_risk  ON cmp_obligation (obligation_type, risk);
CREATE UNIQUE INDEX ux_cmp_next_cycle ON cmp_obligation (previous_id) WHERE previous_id IS NOT NULL;  -- one next cycle
SELECT sys_attach_std_triggers('cmp_obligation');

-- Scheduled reminders generated from cfg_alert_rule offsets (T-90 … T-1).
-- Rebuilt when the due date, owner or rule changes.
CREATE TABLE cmp_reminder (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  obligation_id uuid        NOT NULL REFERENCES cmp_obligation (id),
  rule_id       uuid,                                      -- → cfg_alert_rule (soft)
  offset_days   integer     NOT NULL,
  fire_on       date        NOT NULL,
  audience      text        NOT NULL DEFAULT 'internal' CHECK (audience IN ('internal', 'client')),
  status        text        NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'sent', 'skipped', 'cancelled')),
  sent_at       timestamptz,
  UNIQUE (obligation_id, offset_days, audience)
);
CREATE INDEX ix_cmp_reminder_due ON cmp_reminder (fire_on) WHERE status = 'scheduled';

CREATE TABLE cmp_escalation (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  obligation_id   uuid        NOT NULL REFERENCES cmp_obligation (id),
  rule_id         uuid,
  level           smallint    NOT NULL DEFAULT 1,
  escalated_to    uuid        NOT NULL,
  escalated_at    timestamptz NOT NULL DEFAULT now(),
  acknowledged_at timestamptz,
  acknowledged_by uuid
);
CREATE INDEX ix_cmp_escalation ON cmp_escalation (obligation_id, level);
