-- =============================================================================
-- FIRM DATABASE · 02 · Firm configuration, master data, templates, retention
-- Everything the client has not locked yet is configuration, not schema:
-- statuses, types, priorities, mandatory fields, alert offsets, retention.
-- Requirements: FR-011, FR-014, FR-044, FR-060, FR-075, FR-092, FR-120..122,
-- DATA-009, SEC-010, NFR-018.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- White-label profile (singleton). Only --accent is set by the firm.
CREATE TABLE firm_profile (
  singleton      BOOLEAN      PRIMARY KEY DEFAULT true CHECK (singleton = TRUE),
  firm_id        BINARY(16)   NOT NULL,      -- id in the Miaki control plane; the only cross-plane identifier
  firm_code      VARCHAR(64)  NOT NULL,      -- also the database name suffix: firm_<code>
  name           VARCHAR(300) NOT NULL,
  legal_name     VARCHAR(300),
  tagline        VARCHAR(255),
  motto          TEXT,
  firm_values    JSON         NOT NULL DEFAULT (JSON_ARRAY()),
  logo_ref       VARCHAR(255),
  hero_image_ref VARCHAR(255),
  accent_color   VARCHAR(64)  NOT NULL CHECK (REGEXP_LIKE(accent_color, '^#[0-9A-Fa-f]{6}$', 'c')),
  portal_welcome TEXT,
  timezone       VARCHAR(64)  NOT NULL DEFAULT 'Asia/Dhaka',     -- NFR-009
  locale         VARCHAR(64)  NOT NULL DEFAULT 'en',
  date_format    VARCHAR(64)  NOT NULL DEFAULT 'DD MMM YYYY',
  data_region    VARCHAR(64)  NOT NULL,                          -- fixed at onboarding
  updated_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by     BINARY(16),
  row_version    INTEGER      NOT NULL DEFAULT 1
);

-- Key/value settings by namespace: security, session, capacity, readiness,
-- notifications, portal, ai, intake. New policy = new key, no migration.
CREATE TABLE cfg_setting (
  namespace   VARCHAR(64) NOT NULL,
  setting_key VARCHAR(64) NOT NULL,
  value       JSON        NOT NULL,
  description TEXT,
  updated_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16),
  row_version INTEGER     NOT NULL DEFAULT 1,
  PRIMARY KEY (namespace, setting_key)
);

-- Code lists: firm vocabulary. "semantic" keeps reporting stable when a firm
-- renames or adds values (FAQ Q45). "tone" maps to the badge tone (DESIGN_GUIDE §5.1).
-- Lists: priority, document_type, evidence_type, obligation_type, interaction_type,
-- source_type, event_type, hearing_outcome, matter_outcome, closure_reason,
-- client_type, industry, relationship_type, party_role, seniority, court,
-- intake_reject_reason, client_request_type, knowledge_tag, research_source.
CREATE TABLE cfg_code (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  list_code   VARCHAR(64)  NOT NULL,
  code        VARCHAR(64)  NOT NULL,
  label       VARCHAR(300) NOT NULL,
  semantic    VARCHAR(255),
  tone        VARCHAR(255) CHECK (tone IN ('neutral', 'info', 'ok', 'warn', 'bad', 'ai', 'accent')),
  sort        SMALLINT     NOT NULL DEFAULT 0,
  attrs       JSON         NOT NULL DEFAULT (JSON_OBJECT()),   -- document_type → {"default_visibility":"internal"} (FR-122)
  status      VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  is_system   BOOLEAN      NOT NULL DEFAULT false,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16),
  updated_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16),
  row_version INTEGER      NOT NULL DEFAULT 1,
  UNIQUE (list_code, code)
);
CREATE TRIGGER cfg_code_no_delete BEFORE DELETE ON cfg_code FOR EACH ROW CALL sys_forbid_delete('cfg_code');

CREATE TABLE cfg_practice_area (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  code        VARCHAR(64)  NOT NULL UNIQUE,
  name        VARCHAR(300) NOT NULL,
  status      VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  sort        SMALLINT     NOT NULL DEFAULT 0,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16),
  updated_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16),
  row_version INTEGER      NOT NULL DEFAULT 1
);
CREATE TRIGGER cfg_practice_area_no_delete BEFORE DELETE ON cfg_practice_area FOR EACH ROW CALL sys_forbid_delete('cfg_practice_area');

CREATE TABLE cfg_matter_type (
  id                     BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  code                   VARCHAR(64)  NOT NULL UNIQUE,
  name                   VARCHAR(300) NOT NULL,
  required_docs_template BINARY(16),                 -- → tpl_template (checklist used at intake step 2)
  status                 VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  sort                   SMALLINT     NOT NULL DEFAULT 0,
  created_at             DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by             BINARY(16),
  updated_at             DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by             BINARY(16),
  row_version            INTEGER      NOT NULL DEFAULT 1
);
CREATE TRIGGER cfg_matter_type_no_delete BEFORE DELETE ON cfg_matter_type FOR EACH ROW CALL sys_forbid_delete('cfg_matter_type');

-- Practice area only offers the matter types linked here (#settings-matters).
CREATE TABLE cfg_practice_area_matter_type (
  practice_area_id BINARY(16) NOT NULL,
  matter_type_id   BINARY(16) NOT NULL,
  PRIMARY KEY (practice_area_id, matter_type_id),
  FOREIGN KEY (practice_area_id) REFERENCES cfg_practice_area (id),
  FOREIGN KEY (matter_type_id) REFERENCES cfg_matter_type (id)
);
CREATE INDEX ix_cfg_pamt_type ON cfg_practice_area_matter_type (matter_type_id);

-- Custom fields (values live in each entity's attrs JSON) and field rules
-- ("mandatory for <practice area> before Create matter", FR-011).
CREATE TABLE cfg_field_def (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  entity_type VARCHAR(64)  NOT NULL,           -- 'matter', 'client', 'intake', 'obligation'
  field_key   VARCHAR(255) NOT NULL,           -- real column name when is_system, else attrs key
  label       VARCHAR(300) NOT NULL,
  data_type   VARCHAR(64)  NOT NULL CHECK (data_type IN ('text', 'number', 'date', 'boolean', 'select',
                                                         'multiselect', 'user', 'client', 'richtext')),
  options     JSON,                          -- select values or code list reference
  is_system   BOOLEAN      NOT NULL DEFAULT false,
  status      VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16),
  updated_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16),
  row_version INTEGER      NOT NULL DEFAULT 1,
  UNIQUE (entity_type, field_key)
);
CREATE TRIGGER cfg_field_def_no_delete BEFORE DELETE ON cfg_field_def FOR EACH ROW CALL sys_forbid_delete('cfg_field_def');

CREATE TABLE cfg_field_rule (
  id               BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  field_def_id     BINARY(16)   NOT NULL,
  practice_area_id BINARY(16),   -- null = every practice area
  at_event         VARCHAR(100) NOT NULL DEFAULT 'matter.create',    -- 'matter.create', 'matter.close'
  rule             VARCHAR(64)  NOT NULL DEFAULT 'required' CHECK (rule IN ('required', 'hidden', 'read_only')),
  status           VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER      NOT NULL DEFAULT 1,
  area_key         BINARY(16)   AS (COALESCE(practice_area_id, 0x00000000000000000000000000000000)) VIRTUAL,
  active_key       TINYINT      AS (IF(status = 'active', 1, NULL)) VIRTUAL,
  FOREIGN KEY (field_def_id) REFERENCES cfg_field_def (id),
  FOREIGN KEY (practice_area_id) REFERENCES cfg_practice_area (id)
);
CREATE UNIQUE INDEX ux_cfg_field_rule ON cfg_field_rule (field_def_id, area_key, at_event, active_key);
CREATE TRIGGER cfg_field_rule_no_delete BEFORE DELETE ON cfg_field_rule FOR EACH ROW CALL sys_forbid_delete('cfg_field_rule');

-- Configurable workflows (FR-014, SRS §6.1). workflow_code: 'matter', 'task',
-- 'client_action', 'obligation', 'document'. Seeded from the starter pack.
CREATE TABLE cfg_status_transition (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  workflow_code   VARCHAR(64)  NOT NULL,
  from_status     VARCHAR(64)  NOT NULL,
  to_status       VARCHAR(64)  NOT NULL,
  reason_required BOOLEAN      NOT NULL DEFAULT true,
  permission_code VARCHAR(100),                       -- e.g. 'matter.reopen'
  status          VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by      BINARY(16),
  updated_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by      BINARY(16),
  row_version     INTEGER      NOT NULL DEFAULT 1,
  UNIQUE (workflow_code, from_status, to_status)
);
CREATE TRIGGER cfg_status_transition_no_delete BEFORE DELETE ON cfg_status_transition FOR EACH ROW CALL sys_forbid_delete('cfg_status_transition');

-- Versioned checklists and templates; only approved versions are used (FR-044, FR-074).
CREATE TABLE tpl_template (
  id                 BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  kind               VARCHAR(64)  NOT NULL CHECK (kind IN ('checklist', 'document', 'email', 'brief_format',
                                                           'client_action', 'starter')),
  code               VARCHAR(64)  NOT NULL,
  name               VARCHAR(300) NOT NULL,
  matter_type_id     BINARY(16),
  obligation_type    VARCHAR(64),                    -- cfg_code list 'obligation_type'
  current_version_id BINARY(16),                    -- latest approved version
  status             VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by         BINARY(16),
  updated_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by         BINARY(16),
  row_version        INTEGER      NOT NULL DEFAULT 1,
  UNIQUE (kind, code),
  FOREIGN KEY (matter_type_id) REFERENCES cfg_matter_type (id)
);
CREATE TRIGGER tpl_template_no_delete BEFORE DELETE ON tpl_template FOR EACH ROW CALL sys_forbid_delete('tpl_template');

CREATE TABLE tpl_template_version (
  id               BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  template_id      BINARY(16)  NOT NULL,
  version_no       INTEGER     NOT NULL,
  status           VARCHAR(64) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'in_review', 'approved', 'retired')),
  body             JSON        NOT NULL,       -- checklist items, email subject/body, brief headings
  file_document_id BINARY(16),                       -- → doc_document (soft) for .docx templates
  change_note      TEXT,
  approved_by      BINARY(16),
  approved_at      DATETIME(6),
  created_at       DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  UNIQUE (template_id, version_no),
  CHECK (status <> 'approved' OR approved_at IS NOT NULL),
  FOREIGN KEY (template_id) REFERENCES tpl_template (id)
);
ALTER TABLE tpl_template
  ADD CONSTRAINT fk_tpl_current_version FOREIGN KEY (current_version_id) REFERENCES tpl_template_version (id);

-- Reminder and escalation rules (FR-075, FR-076, FR-082, FR-083).
CREATE TABLE cfg_alert_rule (
  id                  BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  rule_kind           VARCHAR(64)  NOT NULL CHECK (rule_kind IN ('reminder', 'escalation')),
  target              VARCHAR(255) NOT NULL CHECK (target IN ('obligation', 'task', 'hearing', 'client_action',
                                                             'document_request', 'matter')),
  applies_to          VARCHAR(64)  NOT NULL DEFAULT 'any'
                      CHECK (applies_to IN ('any', 'obligation_type', 'risk', 'client', 'owner', 'priority')),
  applies_value       VARCHAR(255),                     -- code, risk level or uuid as text
  offsets_days        JSON           ,                -- reminders: {90,60,30,14,7,1} (T-minus)
  escalate_after_days INTEGER,                  -- escalation: days overdue
  recipients          JSON         NOT NULL DEFAULT (JSON_ARRAY()),   -- [{"role":"owner"},{"role":"matter_lead"}]
  escalate_to         JSON,
  channels            JSON                 NOT NULL DEFAULT (JSON_ARRAY('in_app', 'email')),
  status              VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by          BINARY(16),
  updated_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by          BINARY(16),
  row_version         INTEGER      NOT NULL DEFAULT 1,
  CHECK ((applies_to = 'any') = (applies_value IS NULL))
);
CREATE TRIGGER cfg_alert_rule_no_delete BEFORE DELETE ON cfg_alert_rule FOR EACH ROW CALL sys_forbid_delete('cfg_alert_rule');

-- Retention (SEC-010, NFR-018: durations are firm policy, still OPEN).
CREATE TABLE cfg_retention_policy (
  id           BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  record_type  VARCHAR(64)   NOT NULL UNIQUE,      -- 'matter', 'document', 'audit_event', 'notification', 'login_event'
  retain_months SMALLINT     NOT NULL CHECK (retain_months > 0),   -- months; 13 = 13 months, 120 = 10 years
  basis        VARCHAR(64)   NOT NULL CHECK (basis IN ('closed_at', 'created_at', 'archived_at', 'occurred_at')),
  action_after VARCHAR(64)   NOT NULL CHECK (action_after IN ('review', 'archive_cold', 'anonymise', 'delete')),
  policy_ref   VARCHAR(255),
  status       VARCHAR(64)   NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  created_at   DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by   BINARY(16),
  updated_at   DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by   BINARY(16),
  row_version  INTEGER       NOT NULL DEFAULT 1
);
CREATE TRIGGER cfg_retention_policy_no_delete BEFORE DELETE ON cfg_retention_policy FOR EACH ROW CALL sys_forbid_delete('cfg_retention_policy');

CREATE TABLE legal_hold (
  id             BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  scope_type     VARCHAR(64)   NOT NULL CHECK (scope_type IN ('matter', 'client', 'document', 'user')),
  scope_id       BINARY(16)    NOT NULL,
  reason         VARCHAR(1000) NOT NULL,
  placed_by      BINARY(16)    NOT NULL,
  placed_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  released_by    BINARY(16),
  released_at    DATETIME(6),
  release_reason VARCHAR(1000),
  CHECK (released_at IS NULL OR release_reason IS NOT NULL)
);
CREATE INDEX ix_legal_hold_active ON legal_hold (scope_type, scope_id);

CREATE TABLE retention_run (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  record_type     VARCHAR(64)  NOT NULL,
  cutoff          DATETIME(6)  NOT NULL,
  status          VARCHAR(64)  NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'pending_approval', 'approved', 'running', 'completed', 'rejected', 'failed')),
  candidate_count INTEGER,
  held_count      INTEGER,                  -- skipped because of legal hold
  processed_count INTEGER,
  approval_id     BINARY(16),                     -- → wf_approval_request
  report_ref      VARCHAR(255),                     -- object storage key of the run report
  started_at      DATETIME(6),
  finished_at     DATETIME(6),
  created_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by      BINARY(16),
  updated_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by      BINARY(16),
  row_version     INTEGER      NOT NULL DEFAULT 1
);
CREATE TRIGGER retention_run_no_delete BEFORE DELETE ON retention_run FOR EACH ROW CALL sys_forbid_delete('retention_run');

-- Saved views and saved report views (FR-025, FR-091, FR-105, FR-125).
CREATE TABLE saved_view (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  owner_id    BINARY(16)   NOT NULL,
  screen_code VARCHAR(64)  NOT NULL,           -- 'matters', 'tasks', 'documents', 'report.capacity'
  name        VARCHAR(300) NOT NULL,
  filters     JSON         NOT NULL DEFAULT (JSON_OBJECT()),
  columns     JSON,
  sort        JSON,
  layout      VARCHAR(255) CHECK (layout IN ('list', 'board')),
  sharing     VARCHAR(255) NOT NULL DEFAULT 'private' CHECK (sharing IN ('private', 'shared')),
  shared_with JSON,                          -- {"roles":[...],"users":[...]}
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16),
  row_version INTEGER      NOT NULL DEFAULT 1,
  archived_at DATETIME(6)
);
CREATE INDEX ix_saved_view_owner ON saved_view (owner_id, screen_code);

-- KPI catalogue (FR-092, FR-095).
CREATE TABLE kpi_definition (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  code            VARCHAR(64)  NOT NULL UNIQUE,
  name            VARCHAR(300) NOT NULL,
  formula         VARCHAR(255) NOT NULL,
  grain           VARCHAR(255) NOT NULL,
  date_basis      VARCHAR(255) NOT NULL,
  default_filters JSON         NOT NULL DEFAULT (JSON_OBJECT()),
  drilldown_view  VARCHAR(255),                         -- screen + filter the number opens (FR-093)
  status          VARCHAR(64)  NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'archived')),
  updated_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by      BINARY(16),
  row_version     INTEGER      NOT NULL DEFAULT 1
);

-- Integrations (INT-001..010). Secrets never in the database: secret_ref = vault path.
CREATE TABLE sys_integration (
  id             BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  kind           VARCHAR(64)  NOT NULL CHECK (kind IN ('sso', 'calendar', 'smtp', 'search_index', 'malware_scan',
                                                      'hr_calendar', 'ai_provider', 'legal_research', 'sms',
                                                      'esign', 'messaging')),
  name           VARCHAR(300) NOT NULL,
  status         VARCHAR(64)  NOT NULL DEFAULT 'not_connected'
                 CHECK (status IN ('not_connected', 'connected', 'degraded', 'failed', 'disabled')),
  config         JSON         NOT NULL DEFAULT (JSON_OBJECT()),
  secret_ref     VARCHAR(255),
  last_health_at DATETIME(6),
  last_error     TEXT,
  updated_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by     BINARY(16),
  row_version    INTEGER      NOT NULL DEFAULT 1,
  UNIQUE (kind, name)
);

-- Full data export prepared inside the portal; only firm admins download (#settings-subscription).
CREATE TABLE data_export_request (
  id           BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  scope        VARCHAR(64)  NOT NULL CHECK (scope IN ('full', 'client', 'matter', 'report')),
  scope_id     BINARY(16),
  format       VARCHAR(64)  NOT NULL CHECK (format IN ('csv', 'xlsx', 'json', 'pdf', 'zip')),
  status       VARCHAR(64)  NOT NULL DEFAULT 'requested'
                CHECK (status IN ('requested', 'preparing', 'ready', 'downloaded', 'expired', 'failed')),
  storage_ref  VARCHAR(255),
  row_count    INTEGER,
  expires_at   DATETIME(6),
  requested_by BINARY(16)   NOT NULL,
  requested_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  finished_at  DATETIME(6)
);

-- Configuration history for every cfg/tpl change (FR-121). Filled by triggers below.
CREATE TABLE cfg_change_log (
  id         BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  table_name  VARCHAR(64)  NOT NULL,
  record_key  VARCHAR(255) NOT NULL,
  operation   VARCHAR(64)  NOT NULL CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
  before_data JSON,
  after_data  JSON,
  changed_by BINARY(16),
  changed_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);
CREATE INDEX ix_cfg_change_log_record ON cfg_change_log (table_name, record_key, changed_at DESC);
CREATE TRIGGER cfg_change_log_no_update BEFORE UPDATE ON cfg_change_log FOR EACH ROW CALL sys_append_only('cfg_change_log');
CREATE TRIGGER cfg_change_log_no_delete BEFORE DELETE ON cfg_change_log FOR EACH ROW CALL sys_append_only('cfg_change_log');

-- Generated from the table definitions above (one set per tracked table). When a
-- tracked table gains a column, regenerate or add it to the JSON_OBJECT lists.
-- (MySQL triggers cannot serialise a whole row the way PostgreSQL to_jsonb() does.)

-- firm_profile
CREATE TRIGGER firm_profile_cfg_ins AFTER INSERT ON firm_profile FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('firm_profile', NEW.firm_code, 'INSERT',
    JSON_OBJECT('singleton', NEW.singleton, 'firm_id', BIN_TO_UUID(NEW.firm_id),
      'firm_code', NEW.firm_code, 'name', NEW.name, 'legal_name', NEW.legal_name,
      'tagline', NEW.tagline, 'motto', NEW.motto, 'firm_values', NEW.firm_values,
      'logo_ref', NEW.logo_ref, 'hero_image_ref', NEW.hero_image_ref,
      'accent_color', NEW.accent_color, 'portal_welcome', NEW.portal_welcome,
      'timezone', NEW.timezone, 'locale', NEW.locale, 'date_format', NEW.date_format,
      'data_region', NEW.data_region, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER firm_profile_cfg_upd AFTER UPDATE ON firm_profile FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('firm_profile', NEW.firm_code, 'UPDATE',
    JSON_OBJECT('singleton', OLD.singleton, 'firm_id', BIN_TO_UUID(OLD.firm_id),
      'firm_code', OLD.firm_code, 'name', OLD.name, 'legal_name', OLD.legal_name,
      'tagline', OLD.tagline, 'motto', OLD.motto, 'firm_values', OLD.firm_values,
      'logo_ref', OLD.logo_ref, 'hero_image_ref', OLD.hero_image_ref,
      'accent_color', OLD.accent_color, 'portal_welcome', OLD.portal_welcome,
      'timezone', OLD.timezone, 'locale', OLD.locale, 'date_format', OLD.date_format,
      'data_region', OLD.data_region, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('singleton', NEW.singleton, 'firm_id', BIN_TO_UUID(NEW.firm_id),
      'firm_code', NEW.firm_code, 'name', NEW.name, 'legal_name', NEW.legal_name,
      'tagline', NEW.tagline, 'motto', NEW.motto, 'firm_values', NEW.firm_values,
      'logo_ref', NEW.logo_ref, 'hero_image_ref', NEW.hero_image_ref,
      'accent_color', NEW.accent_color, 'portal_welcome', NEW.portal_welcome,
      'timezone', NEW.timezone, 'locale', NEW.locale, 'date_format', NEW.date_format,
      'data_region', NEW.data_region, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER firm_profile_cfg_del AFTER DELETE ON firm_profile FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('firm_profile', OLD.firm_code, 'DELETE',
    JSON_OBJECT('singleton', OLD.singleton, 'firm_id', BIN_TO_UUID(OLD.firm_id),
      'firm_code', OLD.firm_code, 'name', OLD.name, 'legal_name', OLD.legal_name,
      'tagline', OLD.tagline, 'motto', OLD.motto, 'firm_values', OLD.firm_values,
      'logo_ref', OLD.logo_ref, 'hero_image_ref', OLD.hero_image_ref,
      'accent_color', OLD.accent_color, 'portal_welcome', OLD.portal_welcome,
      'timezone', OLD.timezone, 'locale', OLD.locale, 'date_format', OLD.date_format,
      'data_region', OLD.data_region, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- cfg_setting
CREATE TRIGGER cfg_setting_cfg_ins AFTER INSERT ON cfg_setting FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_setting', CONCAT(NEW.namespace, '.', NEW.setting_key), 'INSERT',
    JSON_OBJECT('namespace', NEW.namespace, 'setting_key', NEW.setting_key, 'value', NEW.value,
      'description', NEW.description, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_setting_cfg_upd AFTER UPDATE ON cfg_setting FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_setting', CONCAT(NEW.namespace, '.', NEW.setting_key), 'UPDATE',
    JSON_OBJECT('namespace', OLD.namespace, 'setting_key', OLD.setting_key, 'value', OLD.value,
      'description', OLD.description, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('namespace', NEW.namespace, 'setting_key', NEW.setting_key, 'value', NEW.value,
      'description', NEW.description, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_setting_cfg_del AFTER DELETE ON cfg_setting FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_setting', CONCAT(OLD.namespace, '.', OLD.setting_key), 'DELETE',
    JSON_OBJECT('namespace', OLD.namespace, 'setting_key', OLD.setting_key, 'value', OLD.value,
      'description', OLD.description, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- cfg_code
CREATE TRIGGER cfg_code_cfg_ins AFTER INSERT ON cfg_code FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_code', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'list_code', NEW.list_code, 'code', NEW.code,
      'label', NEW.label, 'semantic', NEW.semantic, 'tone', NEW.tone, 'sort', NEW.sort,
      'attrs', NEW.attrs, 'status', NEW.status, 'is_system', NEW.is_system,
      'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_code_cfg_upd AFTER UPDATE ON cfg_code FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_code', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'list_code', OLD.list_code, 'code', OLD.code,
      'label', OLD.label, 'semantic', OLD.semantic, 'tone', OLD.tone, 'sort', OLD.sort,
      'attrs', OLD.attrs, 'status', OLD.status, 'is_system', OLD.is_system,
      'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'list_code', NEW.list_code, 'code', NEW.code,
      'label', NEW.label, 'semantic', NEW.semantic, 'tone', NEW.tone, 'sort', NEW.sort,
      'attrs', NEW.attrs, 'status', NEW.status, 'is_system', NEW.is_system,
      'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_code_cfg_del AFTER DELETE ON cfg_code FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_code', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'list_code', OLD.list_code, 'code', OLD.code,
      'label', OLD.label, 'semantic', OLD.semantic, 'tone', OLD.tone, 'sort', OLD.sort,
      'attrs', OLD.attrs, 'status', OLD.status, 'is_system', OLD.is_system,
      'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    @app_user_id);

-- cfg_practice_area
CREATE TRIGGER cfg_practice_area_cfg_ins AFTER INSERT ON cfg_practice_area FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_practice_area', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name, 'status', NEW.status,
      'sort', NEW.sort, 'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_practice_area_cfg_upd AFTER UPDATE ON cfg_practice_area FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_practice_area', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name, 'status', OLD.status,
      'sort', OLD.sort, 'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name, 'status', NEW.status,
      'sort', NEW.sort, 'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_practice_area_cfg_del AFTER DELETE ON cfg_practice_area FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_practice_area', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name, 'status', OLD.status,
      'sort', OLD.sort, 'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    @app_user_id);

-- cfg_matter_type
CREATE TRIGGER cfg_matter_type_cfg_ins AFTER INSERT ON cfg_matter_type FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_matter_type', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name,
      'required_docs_template', BIN_TO_UUID(NEW.required_docs_template), 'status', NEW.status,
      'sort', NEW.sort, 'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_matter_type_cfg_upd AFTER UPDATE ON cfg_matter_type FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_matter_type', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name,
      'required_docs_template', BIN_TO_UUID(OLD.required_docs_template), 'status', OLD.status,
      'sort', OLD.sort, 'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name,
      'required_docs_template', BIN_TO_UUID(NEW.required_docs_template), 'status', NEW.status,
      'sort', NEW.sort, 'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_matter_type_cfg_del AFTER DELETE ON cfg_matter_type FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_matter_type', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name,
      'required_docs_template', BIN_TO_UUID(OLD.required_docs_template), 'status', OLD.status,
      'sort', OLD.sort, 'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    @app_user_id);

-- cfg_practice_area_matter_type
CREATE TRIGGER cfg_practice_area_matter_type_cfg_ins AFTER INSERT ON cfg_practice_area_matter_type FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_practice_area_matter_type', CONCAT(BIN_TO_UUID(NEW.practice_area_id), '/', BIN_TO_UUID(NEW.matter_type_id)), 'INSERT',
    JSON_OBJECT('practice_area_id', BIN_TO_UUID(NEW.practice_area_id),
      'matter_type_id', BIN_TO_UUID(NEW.matter_type_id)),
    @app_user_id);
CREATE TRIGGER cfg_practice_area_matter_type_cfg_upd AFTER UPDATE ON cfg_practice_area_matter_type FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_practice_area_matter_type', CONCAT(BIN_TO_UUID(NEW.practice_area_id), '/', BIN_TO_UUID(NEW.matter_type_id)), 'UPDATE',
    JSON_OBJECT('practice_area_id', BIN_TO_UUID(OLD.practice_area_id),
      'matter_type_id', BIN_TO_UUID(OLD.matter_type_id)),
    JSON_OBJECT('practice_area_id', BIN_TO_UUID(NEW.practice_area_id),
      'matter_type_id', BIN_TO_UUID(NEW.matter_type_id)),
    @app_user_id);
CREATE TRIGGER cfg_practice_area_matter_type_cfg_del AFTER DELETE ON cfg_practice_area_matter_type FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_practice_area_matter_type', CONCAT(BIN_TO_UUID(OLD.practice_area_id), '/', BIN_TO_UUID(OLD.matter_type_id)), 'DELETE',
    JSON_OBJECT('practice_area_id', BIN_TO_UUID(OLD.practice_area_id),
      'matter_type_id', BIN_TO_UUID(OLD.matter_type_id)),
    @app_user_id);

-- cfg_field_def
CREATE TRIGGER cfg_field_def_cfg_ins AFTER INSERT ON cfg_field_def FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_field_def', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'entity_type', NEW.entity_type, 'field_key', NEW.field_key,
      'label', NEW.label, 'data_type', NEW.data_type, 'options', NEW.options,
      'is_system', NEW.is_system, 'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_field_def_cfg_upd AFTER UPDATE ON cfg_field_def FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_field_def', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'entity_type', OLD.entity_type, 'field_key', OLD.field_key,
      'label', OLD.label, 'data_type', OLD.data_type, 'options', OLD.options,
      'is_system', OLD.is_system, 'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'entity_type', NEW.entity_type, 'field_key', NEW.field_key,
      'label', NEW.label, 'data_type', NEW.data_type, 'options', NEW.options,
      'is_system', NEW.is_system, 'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_field_def_cfg_del AFTER DELETE ON cfg_field_def FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_field_def', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'entity_type', OLD.entity_type, 'field_key', OLD.field_key,
      'label', OLD.label, 'data_type', OLD.data_type, 'options', OLD.options,
      'is_system', OLD.is_system, 'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- cfg_field_rule
CREATE TRIGGER cfg_field_rule_cfg_ins AFTER INSERT ON cfg_field_rule FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_field_rule', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'field_def_id', BIN_TO_UUID(NEW.field_def_id),
      'practice_area_id', BIN_TO_UUID(NEW.practice_area_id), 'at_event', NEW.at_event,
      'rule', NEW.rule, 'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_field_rule_cfg_upd AFTER UPDATE ON cfg_field_rule FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_field_rule', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'field_def_id', BIN_TO_UUID(OLD.field_def_id),
      'practice_area_id', BIN_TO_UUID(OLD.practice_area_id), 'at_event', OLD.at_event,
      'rule', OLD.rule, 'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'field_def_id', BIN_TO_UUID(NEW.field_def_id),
      'practice_area_id', BIN_TO_UUID(NEW.practice_area_id), 'at_event', NEW.at_event,
      'rule', NEW.rule, 'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_field_rule_cfg_del AFTER DELETE ON cfg_field_rule FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_field_rule', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'field_def_id', BIN_TO_UUID(OLD.field_def_id),
      'practice_area_id', BIN_TO_UUID(OLD.practice_area_id), 'at_event', OLD.at_event,
      'rule', OLD.rule, 'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- cfg_status_transition
CREATE TRIGGER cfg_status_transition_cfg_ins AFTER INSERT ON cfg_status_transition FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_status_transition', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'workflow_code', NEW.workflow_code,
      'from_status', NEW.from_status, 'to_status', NEW.to_status,
      'reason_required', NEW.reason_required, 'permission_code', NEW.permission_code,
      'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_status_transition_cfg_upd AFTER UPDATE ON cfg_status_transition FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_status_transition', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'workflow_code', OLD.workflow_code,
      'from_status', OLD.from_status, 'to_status', OLD.to_status,
      'reason_required', OLD.reason_required, 'permission_code', OLD.permission_code,
      'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'workflow_code', NEW.workflow_code,
      'from_status', NEW.from_status, 'to_status', NEW.to_status,
      'reason_required', NEW.reason_required, 'permission_code', NEW.permission_code,
      'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_status_transition_cfg_del AFTER DELETE ON cfg_status_transition FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_status_transition', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'workflow_code', OLD.workflow_code,
      'from_status', OLD.from_status, 'to_status', OLD.to_status,
      'reason_required', OLD.reason_required, 'permission_code', OLD.permission_code,
      'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- tpl_template
CREATE TRIGGER tpl_template_cfg_ins AFTER INSERT ON tpl_template FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('tpl_template', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'kind', NEW.kind, 'code', NEW.code, 'name', NEW.name,
      'matter_type_id', BIN_TO_UUID(NEW.matter_type_id), 'obligation_type', NEW.obligation_type,
      'current_version_id', BIN_TO_UUID(NEW.current_version_id), 'status', NEW.status,
      'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER tpl_template_cfg_upd AFTER UPDATE ON tpl_template FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('tpl_template', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'kind', OLD.kind, 'code', OLD.code, 'name', OLD.name,
      'matter_type_id', BIN_TO_UUID(OLD.matter_type_id), 'obligation_type', OLD.obligation_type,
      'current_version_id', BIN_TO_UUID(OLD.current_version_id), 'status', OLD.status,
      'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'kind', NEW.kind, 'code', NEW.code, 'name', NEW.name,
      'matter_type_id', BIN_TO_UUID(NEW.matter_type_id), 'obligation_type', NEW.obligation_type,
      'current_version_id', BIN_TO_UUID(NEW.current_version_id), 'status', NEW.status,
      'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by),
      'updated_at', NEW.updated_at, 'updated_by', BIN_TO_UUID(NEW.updated_by),
      'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER tpl_template_cfg_del AFTER DELETE ON tpl_template FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('tpl_template', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'kind', OLD.kind, 'code', OLD.code, 'name', OLD.name,
      'matter_type_id', BIN_TO_UUID(OLD.matter_type_id), 'obligation_type', OLD.obligation_type,
      'current_version_id', BIN_TO_UUID(OLD.current_version_id), 'status', OLD.status,
      'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by),
      'updated_at', OLD.updated_at, 'updated_by', BIN_TO_UUID(OLD.updated_by),
      'row_version', OLD.row_version),
    @app_user_id);

-- tpl_template_version
CREATE TRIGGER tpl_template_version_cfg_ins AFTER INSERT ON tpl_template_version FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('tpl_template_version', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'template_id', BIN_TO_UUID(NEW.template_id),
      'version_no', NEW.version_no, 'status', NEW.status, 'body', NEW.body,
      'file_document_id', BIN_TO_UUID(NEW.file_document_id), 'change_note', NEW.change_note,
      'approved_by', BIN_TO_UUID(NEW.approved_by), 'approved_at', NEW.approved_at,
      'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by)),
    @app_user_id);
CREATE TRIGGER tpl_template_version_cfg_upd AFTER UPDATE ON tpl_template_version FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('tpl_template_version', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'template_id', BIN_TO_UUID(OLD.template_id),
      'version_no', OLD.version_no, 'status', OLD.status, 'body', OLD.body,
      'file_document_id', BIN_TO_UUID(OLD.file_document_id), 'change_note', OLD.change_note,
      'approved_by', BIN_TO_UUID(OLD.approved_by), 'approved_at', OLD.approved_at,
      'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by)),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'template_id', BIN_TO_UUID(NEW.template_id),
      'version_no', NEW.version_no, 'status', NEW.status, 'body', NEW.body,
      'file_document_id', BIN_TO_UUID(NEW.file_document_id), 'change_note', NEW.change_note,
      'approved_by', BIN_TO_UUID(NEW.approved_by), 'approved_at', NEW.approved_at,
      'created_at', NEW.created_at, 'created_by', BIN_TO_UUID(NEW.created_by)),
    @app_user_id);
CREATE TRIGGER tpl_template_version_cfg_del AFTER DELETE ON tpl_template_version FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('tpl_template_version', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'template_id', BIN_TO_UUID(OLD.template_id),
      'version_no', OLD.version_no, 'status', OLD.status, 'body', OLD.body,
      'file_document_id', BIN_TO_UUID(OLD.file_document_id), 'change_note', OLD.change_note,
      'approved_by', BIN_TO_UUID(OLD.approved_by), 'approved_at', OLD.approved_at,
      'created_at', OLD.created_at, 'created_by', BIN_TO_UUID(OLD.created_by)),
    @app_user_id);

-- cfg_alert_rule
CREATE TRIGGER cfg_alert_rule_cfg_ins AFTER INSERT ON cfg_alert_rule FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_alert_rule', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'rule_kind', NEW.rule_kind, 'target', NEW.target,
      'applies_to', NEW.applies_to, 'applies_value', NEW.applies_value,
      'offsets_days', NEW.offsets_days, 'escalate_after_days', NEW.escalate_after_days,
      'recipients', NEW.recipients, 'escalate_to', NEW.escalate_to, 'channels', NEW.channels,
      'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_alert_rule_cfg_upd AFTER UPDATE ON cfg_alert_rule FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_alert_rule', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'rule_kind', OLD.rule_kind, 'target', OLD.target,
      'applies_to', OLD.applies_to, 'applies_value', OLD.applies_value,
      'offsets_days', OLD.offsets_days, 'escalate_after_days', OLD.escalate_after_days,
      'recipients', OLD.recipients, 'escalate_to', OLD.escalate_to, 'channels', OLD.channels,
      'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'rule_kind', NEW.rule_kind, 'target', NEW.target,
      'applies_to', NEW.applies_to, 'applies_value', NEW.applies_value,
      'offsets_days', NEW.offsets_days, 'escalate_after_days', NEW.escalate_after_days,
      'recipients', NEW.recipients, 'escalate_to', NEW.escalate_to, 'channels', NEW.channels,
      'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_alert_rule_cfg_del AFTER DELETE ON cfg_alert_rule FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_alert_rule', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'rule_kind', OLD.rule_kind, 'target', OLD.target,
      'applies_to', OLD.applies_to, 'applies_value', OLD.applies_value,
      'offsets_days', OLD.offsets_days, 'escalate_after_days', OLD.escalate_after_days,
      'recipients', OLD.recipients, 'escalate_to', OLD.escalate_to, 'channels', OLD.channels,
      'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- cfg_retention_policy
CREATE TRIGGER cfg_retention_policy_cfg_ins AFTER INSERT ON cfg_retention_policy FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('cfg_retention_policy', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'record_type', NEW.record_type,
      'retain_months', NEW.retain_months, 'basis', NEW.basis, 'action_after', NEW.action_after,
      'policy_ref', NEW.policy_ref, 'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_retention_policy_cfg_upd AFTER UPDATE ON cfg_retention_policy FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('cfg_retention_policy', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'record_type', OLD.record_type,
      'retain_months', OLD.retain_months, 'basis', OLD.basis, 'action_after', OLD.action_after,
      'policy_ref', OLD.policy_ref, 'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'record_type', NEW.record_type,
      'retain_months', NEW.retain_months, 'basis', NEW.basis, 'action_after', NEW.action_after,
      'policy_ref', NEW.policy_ref, 'status', NEW.status, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER cfg_retention_policy_cfg_del AFTER DELETE ON cfg_retention_policy FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('cfg_retention_policy', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'record_type', OLD.record_type,
      'retain_months', OLD.retain_months, 'basis', OLD.basis, 'action_after', OLD.action_after,
      'policy_ref', OLD.policy_ref, 'status', OLD.status, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- kpi_definition
CREATE TRIGGER kpi_definition_cfg_ins AFTER INSERT ON kpi_definition FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('kpi_definition', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name, 'formula', NEW.formula,
      'grain', NEW.grain, 'date_basis', NEW.date_basis, 'default_filters', NEW.default_filters,
      'drilldown_view', NEW.drilldown_view, 'status', NEW.status, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER kpi_definition_cfg_upd AFTER UPDATE ON kpi_definition FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('kpi_definition', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name, 'formula', OLD.formula,
      'grain', OLD.grain, 'date_basis', OLD.date_basis, 'default_filters', OLD.default_filters,
      'drilldown_view', OLD.drilldown_view, 'status', OLD.status, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name, 'formula', NEW.formula,
      'grain', NEW.grain, 'date_basis', NEW.date_basis, 'default_filters', NEW.default_filters,
      'drilldown_view', NEW.drilldown_view, 'status', NEW.status, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER kpi_definition_cfg_del AFTER DELETE ON kpi_definition FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('kpi_definition', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name, 'formula', OLD.formula,
      'grain', OLD.grain, 'date_basis', OLD.date_basis, 'default_filters', OLD.default_filters,
      'drilldown_view', OLD.drilldown_view, 'status', OLD.status, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- sys_integration
CREATE TRIGGER sys_integration_cfg_ins AFTER INSERT ON sys_integration FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('sys_integration', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'kind', NEW.kind, 'name', NEW.name, 'status', NEW.status,
      'config', NEW.config, 'secret_ref', NEW.secret_ref, 'last_health_at', NEW.last_health_at,
      'last_error', NEW.last_error, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER sys_integration_cfg_upd AFTER UPDATE ON sys_integration FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('sys_integration', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'kind', OLD.kind, 'name', OLD.name, 'status', OLD.status,
      'config', OLD.config, 'secret_ref', OLD.secret_ref, 'last_health_at', OLD.last_health_at,
      'last_error', OLD.last_error, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'kind', NEW.kind, 'name', NEW.name, 'status', NEW.status,
      'config', NEW.config, 'secret_ref', NEW.secret_ref, 'last_health_at', NEW.last_health_at,
      'last_error', NEW.last_error, 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version),
    @app_user_id);
CREATE TRIGGER sys_integration_cfg_del AFTER DELETE ON sys_integration FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('sys_integration', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'kind', OLD.kind, 'name', OLD.name, 'status', OLD.status,
      'config', OLD.config, 'secret_ref', OLD.secret_ref, 'last_health_at', OLD.last_health_at,
      'last_error', OLD.last_error, 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version),
    @app_user_id);

-- iam_role
CREATE TRIGGER iam_role_cfg_ins AFTER INSERT ON iam_role FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('iam_role', BIN_TO_UUID(NEW.id), 'INSERT',
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name,
      'audience', NEW.audience, 'is_system', NEW.is_system, 'is_privileged', NEW.is_privileged,
      'description', NEW.description, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version,
      'archived_at', NEW.archived_at, 'archived_by', BIN_TO_UUID(NEW.archived_by),
      'archive_reason', NEW.archive_reason),
    @app_user_id);
CREATE TRIGGER iam_role_cfg_upd AFTER UPDATE ON iam_role FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('iam_role', BIN_TO_UUID(NEW.id), 'UPDATE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name,
      'audience', OLD.audience, 'is_system', OLD.is_system, 'is_privileged', OLD.is_privileged,
      'description', OLD.description, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version,
      'archived_at', OLD.archived_at, 'archived_by', BIN_TO_UUID(OLD.archived_by),
      'archive_reason', OLD.archive_reason),
    JSON_OBJECT('id', BIN_TO_UUID(NEW.id), 'code', NEW.code, 'name', NEW.name,
      'audience', NEW.audience, 'is_system', NEW.is_system, 'is_privileged', NEW.is_privileged,
      'description', NEW.description, 'created_at', NEW.created_at,
      'created_by', BIN_TO_UUID(NEW.created_by), 'updated_at', NEW.updated_at,
      'updated_by', BIN_TO_UUID(NEW.updated_by), 'row_version', NEW.row_version,
      'archived_at', NEW.archived_at, 'archived_by', BIN_TO_UUID(NEW.archived_by),
      'archive_reason', NEW.archive_reason),
    @app_user_id);
CREATE TRIGGER iam_role_cfg_del AFTER DELETE ON iam_role FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('iam_role', BIN_TO_UUID(OLD.id), 'DELETE',
    JSON_OBJECT('id', BIN_TO_UUID(OLD.id), 'code', OLD.code, 'name', OLD.name,
      'audience', OLD.audience, 'is_system', OLD.is_system, 'is_privileged', OLD.is_privileged,
      'description', OLD.description, 'created_at', OLD.created_at,
      'created_by', BIN_TO_UUID(OLD.created_by), 'updated_at', OLD.updated_at,
      'updated_by', BIN_TO_UUID(OLD.updated_by), 'row_version', OLD.row_version,
      'archived_at', OLD.archived_at, 'archived_by', BIN_TO_UUID(OLD.archived_by),
      'archive_reason', OLD.archive_reason),
    @app_user_id);

-- iam_role_permission
CREATE TRIGGER iam_role_permission_cfg_ins AFTER INSERT ON iam_role_permission FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, after_data, changed_by)
  VALUES ('iam_role_permission', CONCAT(BIN_TO_UUID(NEW.role_id), '/', NEW.permission_code), 'INSERT',
    JSON_OBJECT('role_id', BIN_TO_UUID(NEW.role_id), 'permission_code', NEW.permission_code,
      'scope', NEW.scope),
    @app_user_id);
CREATE TRIGGER iam_role_permission_cfg_upd AFTER UPDATE ON iam_role_permission FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, after_data, changed_by)
  VALUES ('iam_role_permission', CONCAT(BIN_TO_UUID(NEW.role_id), '/', NEW.permission_code), 'UPDATE',
    JSON_OBJECT('role_id', BIN_TO_UUID(OLD.role_id), 'permission_code', OLD.permission_code,
      'scope', OLD.scope),
    JSON_OBJECT('role_id', BIN_TO_UUID(NEW.role_id), 'permission_code', NEW.permission_code,
      'scope', NEW.scope),
    @app_user_id);
CREATE TRIGGER iam_role_permission_cfg_del AFTER DELETE ON iam_role_permission FOR EACH ROW
  INSERT INTO cfg_change_log (table_name, record_key, operation, before_data, changed_by)
  VALUES ('iam_role_permission', CONCAT(BIN_TO_UUID(OLD.role_id), '/', OLD.permission_code), 'DELETE',
    JSON_OBJECT('role_id', BIN_TO_UUID(OLD.role_id), 'permission_code', OLD.permission_code,
      'scope', OLD.scope),
    @app_user_id);
