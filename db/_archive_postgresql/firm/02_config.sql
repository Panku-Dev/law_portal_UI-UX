-- =============================================================================
-- FIRM SCHEMA · 02 · Firm configuration, master data, templates, retention
-- Everything the client has not locked yet is configuration, not schema:
-- statuses, types, priorities, mandatory fields, alert offsets, retention.
-- Requirements: FR-011, FR-014, FR-044, FR-060, FR-075, FR-092, FR-120..122,
-- DATA-009, SEC-010, NFR-018.
-- =============================================================================

-- White-label profile (singleton). Only --accent is set by the firm.
CREATE TABLE firm_profile (
  singleton      boolean     PRIMARY KEY DEFAULT true CHECK (singleton),
  firm_id        uuid        NOT NULL,      -- id in the Miaki control plane; the only cross-plane identifier
  firm_code      text        NOT NULL,      -- also the schema suffix: firm_<code>
  name           text        NOT NULL,
  legal_name     text,
  tagline        text,
  motto          text,
  firm_values    jsonb       NOT NULL DEFAULT '[]',
  logo_ref       text,
  hero_image_ref text,
  accent_color   text        NOT NULL CHECK (accent_color ~ '^#[0-9A-Fa-f]{6}$'),
  portal_welcome text,
  timezone       text        NOT NULL DEFAULT 'Asia/Dhaka',     -- NFR-009
  locale         text        NOT NULL DEFAULT 'en',
  date_format    text        NOT NULL DEFAULT 'DD MMM YYYY',
  data_region    text        NOT NULL,                          -- fixed at onboarding
  updated_at     timestamptz NOT NULL DEFAULT now(),
  updated_by     uuid,
  row_version    integer     NOT NULL DEFAULT 1
);
CREATE TRIGGER trg_touch BEFORE UPDATE ON firm_profile FOR EACH ROW EXECUTE FUNCTION sys_touch();

-- Key/value settings by namespace: security, session, capacity, readiness,
-- notifications, portal, ai, intake. New policy = new key, no migration.
CREATE TABLE cfg_setting (
  namespace    text        NOT NULL,
  setting_key  text        NOT NULL,
  value        jsonb       NOT NULL,
  description  text,
  updated_at   timestamptz NOT NULL DEFAULT now(),
  updated_by   uuid,
  row_version  integer     NOT NULL DEFAULT 1,
  PRIMARY KEY (namespace, setting_key)
);
CREATE TRIGGER trg_touch BEFORE UPDATE ON cfg_setting FOR EACH ROW EXECUTE FUNCTION sys_touch();

-- Code lists: firm vocabulary. "semantic" keeps reporting stable when a firm
-- renames or adds values (FAQ Q45). "tone" maps to the badge tone (DESIGN_GUIDE §5.1).
-- Lists: priority, document_type, evidence_type, obligation_type, interaction_type,
-- source_type, event_type, hearing_outcome, matter_outcome, closure_reason,
-- client_type, industry, relationship_type, party_role, seniority, court,
-- intake_reject_reason, client_request_type, knowledge_tag, research_source.
CREATE TABLE cfg_code (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  list_code      text        NOT NULL,
  code           text        NOT NULL,
  label          text        NOT NULL,
  semantic       text,
  tone           text        CHECK (tone IN ('neutral', 'info', 'ok', 'warn', 'bad', 'ai', 'accent')),
  sort           smallint    NOT NULL DEFAULT 0,
  attrs          jsonb       NOT NULL DEFAULT '{}',   -- document_type → {"default_visibility":"internal"} (FR-122)
  status         text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  is_system      boolean     NOT NULL DEFAULT false,
  created_at     timestamptz NOT NULL DEFAULT now(),
  created_by     uuid,
  updated_at     timestamptz NOT NULL DEFAULT now(),
  updated_by     uuid,
  row_version    integer     NOT NULL DEFAULT 1,
  UNIQUE (list_code, code)
);
SELECT sys_attach_std_triggers('cfg_code');

CREATE TABLE cfg_practice_area (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  code        text        NOT NULL UNIQUE,
  name        text        NOT NULL,
  status      text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  sort        smallint    NOT NULL DEFAULT 0,
  created_at  timestamptz NOT NULL DEFAULT now(),
  created_by  uuid,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  updated_by  uuid,
  row_version integer     NOT NULL DEFAULT 1
);
SELECT sys_attach_std_triggers('cfg_practice_area');

CREATE TABLE cfg_matter_type (
  id                     uuid        PRIMARY KEY DEFAULT uuidv7(),
  code                   text        NOT NULL UNIQUE,
  name                   text        NOT NULL,
  required_docs_template uuid,                 -- → tpl_template (checklist used at intake step 2)
  status                 text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  sort                   smallint    NOT NULL DEFAULT 0,
  created_at             timestamptz NOT NULL DEFAULT now(),
  created_by             uuid,
  updated_at             timestamptz NOT NULL DEFAULT now(),
  updated_by             uuid,
  row_version            integer     NOT NULL DEFAULT 1
);
SELECT sys_attach_std_triggers('cfg_matter_type');

-- Practice area only offers the matter types linked here (#settings-matters).
CREATE TABLE cfg_practice_area_matter_type (
  practice_area_id uuid NOT NULL REFERENCES cfg_practice_area (id),
  matter_type_id   uuid NOT NULL REFERENCES cfg_matter_type (id),
  PRIMARY KEY (practice_area_id, matter_type_id)
);
CREATE INDEX ix_cfg_pamt_type ON cfg_practice_area_matter_type (matter_type_id);

-- Custom fields (values live in each entity's attrs jsonb) and field rules
-- ("mandatory for <practice area> before Create matter", FR-011).
CREATE TABLE cfg_field_def (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  entity_type text        NOT NULL,           -- 'matter', 'client', 'intake', 'obligation'
  field_key   text        NOT NULL,           -- real column name when is_system, else attrs key
  label       text        NOT NULL,
  data_type   text        NOT NULL CHECK (data_type IN ('text', 'number', 'date', 'boolean', 'select',
                                                         'multiselect', 'user', 'client', 'richtext')),
  options     jsonb,                          -- select values or code list reference
  is_system   boolean     NOT NULL DEFAULT false,
  status      text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at  timestamptz NOT NULL DEFAULT now(),
  created_by  uuid,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  updated_by  uuid,
  row_version integer     NOT NULL DEFAULT 1,
  UNIQUE (entity_type, field_key)
);
SELECT sys_attach_std_triggers('cfg_field_def');

CREATE TABLE cfg_field_rule (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  field_def_id     uuid        NOT NULL REFERENCES cfg_field_def (id),
  practice_area_id uuid        REFERENCES cfg_practice_area (id),   -- null = every practice area
  at_event         text        NOT NULL DEFAULT 'matter.create',    -- 'matter.create', 'matter.close'
  rule             text        NOT NULL DEFAULT 'required' CHECK (rule IN ('required', 'hidden', 'read_only')),
  status           text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1
);
CREATE UNIQUE INDEX ux_cfg_field_rule
  ON cfg_field_rule (field_def_id, coalesce(practice_area_id, '00000000-0000-0000-0000-000000000000'::uuid), at_event)
  WHERE status = 'active';
SELECT sys_attach_std_triggers('cfg_field_rule');

-- Configurable workflows (FR-014, SRS §6.1). workflow_code: 'matter', 'task',
-- 'client_action', 'obligation', 'document'. Seeded from the starter pack.
CREATE TABLE cfg_status_transition (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  workflow_code   text        NOT NULL,
  from_status     text        NOT NULL,
  to_status       text        NOT NULL,
  reason_required boolean     NOT NULL DEFAULT true,
  permission_code text,                       -- e.g. 'matter.reopen'
  status          text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at      timestamptz NOT NULL DEFAULT now(),
  created_by      uuid,
  updated_at      timestamptz NOT NULL DEFAULT now(),
  updated_by      uuid,
  row_version     integer     NOT NULL DEFAULT 1,
  UNIQUE (workflow_code, from_status, to_status)
);
SELECT sys_attach_std_triggers('cfg_status_transition');

-- Versioned checklists and templates; only approved versions are used (FR-044, FR-074).
CREATE TABLE tpl_template (
  id                  uuid        PRIMARY KEY DEFAULT uuidv7(),
  kind                text        NOT NULL CHECK (kind IN ('checklist', 'document', 'email', 'brief_format',
                                                           'client_action', 'starter')),
  code                text        NOT NULL,
  name                text        NOT NULL,
  matter_type_id      uuid        REFERENCES cfg_matter_type (id),
  obligation_type     text,                    -- cfg_code list 'obligation_type'
  current_version_id  uuid,                    -- latest approved version
  status              text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at          timestamptz NOT NULL DEFAULT now(),
  created_by          uuid,
  updated_at          timestamptz NOT NULL DEFAULT now(),
  updated_by          uuid,
  row_version         integer     NOT NULL DEFAULT 1,
  UNIQUE (kind, code)
);
SELECT sys_attach_std_triggers('tpl_template');

CREATE TABLE tpl_template_version (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  template_id      uuid        NOT NULL REFERENCES tpl_template (id),
  version_no       integer     NOT NULL,
  status           text        NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'in_review', 'approved', 'retired')),
  body             jsonb       NOT NULL,       -- checklist items, email subject/body, brief headings
  file_document_id uuid,                       -- → doc_document (soft) for .docx templates
  change_note      text,
  approved_by      uuid,
  approved_at      timestamptz,
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  UNIQUE (template_id, version_no),
  CHECK (status <> 'approved' OR approved_at IS NOT NULL)
);
ALTER TABLE tpl_template
  ADD CONSTRAINT fk_tpl_current_version FOREIGN KEY (current_version_id) REFERENCES tpl_template_version (id);

-- Reminder and escalation rules (FR-075, FR-076, FR-082, FR-083).
CREATE TABLE cfg_alert_rule (
  id                  uuid        PRIMARY KEY DEFAULT uuidv7(),
  rule_kind           text        NOT NULL CHECK (rule_kind IN ('reminder', 'escalation')),
  target              text        NOT NULL CHECK (target IN ('obligation', 'task', 'hearing', 'client_action',
                                                             'document_request', 'matter')),
  applies_to          text        NOT NULL DEFAULT 'any'
                      CHECK (applies_to IN ('any', 'obligation_type', 'risk', 'client', 'owner', 'priority')),
  applies_value       text,                     -- code, risk level or uuid as text
  offsets_days        integer[],                -- reminders: {90,60,30,14,7,1} (T-minus)
  escalate_after_days integer,                  -- escalation: days overdue
  recipients          jsonb       NOT NULL DEFAULT '[]',   -- [{"role":"owner"},{"role":"matter_lead"}]
  escalate_to         jsonb,
  channels            text[]      NOT NULL DEFAULT '{in_app,email}',
  status              text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at          timestamptz NOT NULL DEFAULT now(),
  created_by          uuid,
  updated_at          timestamptz NOT NULL DEFAULT now(),
  updated_by          uuid,
  row_version         integer     NOT NULL DEFAULT 1,
  CHECK ((applies_to = 'any') = (applies_value IS NULL))
);
SELECT sys_attach_std_triggers('cfg_alert_rule');

-- Retention (SEC-010, NFR-018: durations are firm policy, still OPEN).
CREATE TABLE cfg_retention_policy (
  id           uuid        PRIMARY KEY DEFAULT uuidv7(),
  record_type  text        NOT NULL UNIQUE,      -- 'matter', 'document', 'audit_event', 'notification', 'login_event'
  retain_for   interval    NOT NULL,
  basis        text        NOT NULL CHECK (basis IN ('closed_at', 'created_at', 'archived_at', 'occurred_at')),
  action_after text        NOT NULL CHECK (action_after IN ('review', 'archive_cold', 'anonymise', 'delete')),
  policy_ref   text,
  status       text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at   timestamptz NOT NULL DEFAULT now(),
  created_by   uuid,
  updated_at   timestamptz NOT NULL DEFAULT now(),
  updated_by   uuid,
  row_version  integer     NOT NULL DEFAULT 1
);
SELECT sys_attach_std_triggers('cfg_retention_policy');

CREATE TABLE legal_hold (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  scope_type     text        NOT NULL CHECK (scope_type IN ('matter', 'client', 'document', 'user')),
  scope_id       uuid        NOT NULL,
  reason         text        NOT NULL,
  placed_by      uuid        NOT NULL,
  placed_at      timestamptz NOT NULL DEFAULT now(),
  released_by    uuid,
  released_at    timestamptz,
  release_reason text,
  CHECK (released_at IS NULL OR release_reason IS NOT NULL)
);
CREATE INDEX ix_legal_hold_active ON legal_hold (scope_type, scope_id) WHERE released_at IS NULL;

CREATE TABLE retention_run (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  record_type     text        NOT NULL,
  cutoff          timestamptz NOT NULL,
  status          text        NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'pending_approval', 'approved', 'running', 'completed', 'rejected', 'failed')),
  candidate_count integer,
  held_count      integer,                  -- skipped because of legal hold
  processed_count integer,
  approval_id     uuid,                     -- → wf_approval_request
  report_ref      text,                     -- object storage key of the run report
  started_at      timestamptz,
  finished_at     timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  created_by      uuid,
  updated_at      timestamptz NOT NULL DEFAULT now(),
  updated_by      uuid,
  row_version     integer     NOT NULL DEFAULT 1
);
SELECT sys_attach_std_triggers('retention_run');

-- Saved views and saved report views (FR-025, FR-091, FR-105, FR-125).
CREATE TABLE saved_view (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  owner_id    uuid        NOT NULL,
  screen_code text        NOT NULL,           -- 'matters', 'tasks', 'documents', 'report.capacity'
  name        text        NOT NULL,
  filters     jsonb       NOT NULL DEFAULT '{}',
  columns     jsonb,
  sort        jsonb,
  layout      text        CHECK (layout IN ('list', 'board')),
  sharing     text        NOT NULL DEFAULT 'private' CHECK (sharing IN ('private', 'shared')),
  shared_with jsonb,                          -- {"roles":[...],"users":[...]}
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),
  updated_by  uuid,
  row_version integer     NOT NULL DEFAULT 1,
  archived_at timestamptz
);
CREATE INDEX ix_saved_view_owner ON saved_view (owner_id, screen_code) WHERE archived_at IS NULL;
CREATE TRIGGER trg_touch BEFORE UPDATE ON saved_view FOR EACH ROW EXECUTE FUNCTION sys_touch();

-- KPI catalogue (FR-092, FR-095).
CREATE TABLE kpi_definition (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  code            text        NOT NULL UNIQUE,
  name            text        NOT NULL,
  formula         text        NOT NULL,
  grain           text        NOT NULL,
  date_basis      text        NOT NULL,
  default_filters jsonb       NOT NULL DEFAULT '{}',
  drilldown_view  text,                         -- screen + filter the number opens (FR-093)
  status          text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  updated_at      timestamptz NOT NULL DEFAULT now(),
  updated_by      uuid,
  row_version     integer     NOT NULL DEFAULT 1
);
CREATE TRIGGER trg_touch BEFORE UPDATE ON kpi_definition FOR EACH ROW EXECUTE FUNCTION sys_touch();

-- Integrations (INT-001..010). Secrets never in the database: secret_ref = vault path.
CREATE TABLE sys_integration (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  kind           text        NOT NULL CHECK (kind IN ('sso', 'calendar', 'smtp', 'search_index', 'malware_scan',
                                                      'hr_calendar', 'ai_provider', 'legal_research', 'sms',
                                                      'esign', 'messaging')),
  name           text        NOT NULL,
  status         text        NOT NULL DEFAULT 'not_connected'
                 CHECK (status IN ('not_connected', 'connected', 'degraded', 'failed', 'disabled')),
  config         jsonb       NOT NULL DEFAULT '{}',
  secret_ref     text,
  last_health_at timestamptz,
  last_error     text,
  updated_at     timestamptz NOT NULL DEFAULT now(),
  updated_by     uuid,
  row_version    integer     NOT NULL DEFAULT 1,
  UNIQUE (kind, name)
);
CREATE TRIGGER trg_touch BEFORE UPDATE ON sys_integration FOR EACH ROW EXECUTE FUNCTION sys_touch();

-- Full data export prepared inside the portal; only firm admins download (#settings-subscription).
CREATE TABLE data_export_request (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  scope         text        NOT NULL CHECK (scope IN ('full', 'client', 'matter', 'report')),
  scope_id      uuid,
  format        text        NOT NULL CHECK (format IN ('csv', 'xlsx', 'json', 'pdf', 'zip')),
  status        text        NOT NULL DEFAULT 'requested'
                CHECK (status IN ('requested', 'preparing', 'ready', 'downloaded', 'expired', 'failed')),
  storage_ref   text,
  row_count     integer,
  expires_at    timestamptz,
  requested_by  uuid        NOT NULL,
  requested_at  timestamptz NOT NULL DEFAULT now(),
  finished_at   timestamptz
);

-- Configuration history for every cfg/tpl change (FR-121). Generic trigger.
CREATE TABLE cfg_change_log (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  table_name  text        NOT NULL,
  record_key  text        NOT NULL,
  operation   text        NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
  before      jsonb,
  after       jsonb,
  changed_by  uuid,
  changed_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_cfg_change_log_record ON cfg_change_log (table_name, record_key, changed_at DESC);
SELECT sys_make_append_only('cfg_change_log');

CREATE FUNCTION cfg_track_change() RETURNS trigger
LANGUAGE plpgsql
SET search_path FROM CURRENT AS $$
DECLARE
  v_row jsonb := CASE WHEN TG_OP = 'DELETE' THEN to_jsonb(OLD) ELSE to_jsonb(NEW) END;
BEGIN
  INSERT INTO cfg_change_log (table_name, record_key, operation, before, after, changed_by)
  VALUES (TG_TABLE_NAME,
          coalesce(v_row ->> 'id', (v_row ->> 'namespace') || '.' || (v_row ->> 'setting_key'), v_row ->> 'firm_code', '-'),
          TG_OP,
          CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END,
          CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END,
          nullif(current_setting('app.user_id', true), '')::uuid);
  RETURN NULL;
END $$;

DO $$
DECLARE t text;
BEGIN
  FOREACH t IN ARRAY ARRAY['firm_profile', 'cfg_setting', 'cfg_code', 'cfg_practice_area', 'cfg_matter_type',
                           'cfg_practice_area_matter_type', 'cfg_field_def', 'cfg_field_rule',
                           'cfg_status_transition', 'tpl_template', 'tpl_template_version', 'cfg_alert_rule',
                           'cfg_retention_policy', 'kpi_definition', 'sys_integration',
                           'iam_role', 'iam_role_permission']
  LOOP
    EXECUTE format('CREATE TRIGGER trg_cfg_track AFTER INSERT OR UPDATE OR DELETE ON %I '
                   'FOR EACH ROW EXECUTE FUNCTION cfg_track_change()', t);
  END LOOP;
END $$;
