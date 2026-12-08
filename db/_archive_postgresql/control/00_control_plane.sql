-- =============================================================================
-- MIAKI CONTROL PLANE · separate database (e.g. miaki_control), schema ctl
-- -----------------------------------------------------------------------------
-- Holds ONLY: firm accounts, tenant placement (shard map), plans, billing,
-- usage TOTALS, support tickets/chats, platform status, Miaki staff, approvals
-- and the console audit log.
-- It NEVER holds firm content: no matters, clients, documents, messages, notes,
-- or counts/titles of them (DESIGN_GUIDE §6.3, CLAUDE.md rule 12).
-- No foreign data wrapper, dblink or replication from firm schemas into here.
-- Target: PostgreSQL 18+.
-- =============================================================================

CREATE SCHEMA IF NOT EXISTS ctl;
SET search_path TO ctl, public;

CREATE FUNCTION ctl_touch() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := now(); NEW.row_version := OLD.row_version + 1; RETURN NEW; END $$;

CREATE FUNCTION ctl_append_only() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege'; END $$;

-- ---------------------------------------------------------------------------
-- Firms and their lifecycle
-- Onboarding → Trial → Live → Past due → Suspended → Offboarding → Closed
-- ---------------------------------------------------------------------------
CREATE TABLE firm (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),    -- = firm_profile.firm_id inside the firm schema
  firm_code         text        NOT NULL UNIQUE CHECK (firm_code ~ '^[a-z][a-z0-9_]{1,30}$'),  -- schema firm_<code>
  legal_name        text        NOT NULL,
  display_name      text        NOT NULL,
  country           text        NOT NULL DEFAULT 'BD',
  lifecycle_status  text        NOT NULL DEFAULT 'onboarding'
                    CHECK (lifecycle_status IN ('onboarding', 'trial', 'live', 'past_due', 'suspended',
                                                'offboarding', 'closed')),
  status_changed_at timestamptz NOT NULL DEFAULT now(),
  trial_ends_on     date,
  account_owner_id  uuid,                                        -- → staff
  created_at        timestamptz NOT NULL DEFAULT now(),
  created_by        uuid,
  updated_at        timestamptz NOT NULL DEFAULT now(),
  updated_by        uuid,
  row_version       integer     NOT NULL DEFAULT 1
);
CREATE TRIGGER trg_touch BEFORE UPDATE ON firm FOR EACH ROW EXECUTE FUNCTION ctl_touch();

CREATE TABLE firm_status_history (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  firm_id     uuid        NOT NULL REFERENCES firm (id),
  from_status text,
  to_status   text        NOT NULL,
  reason      text        NOT NULL,
  approval_id uuid,                                              -- suspension / offboarding need Owner approval
  changed_by  uuid        NOT NULL,
  changed_at  timestamptz NOT NULL DEFAULT now()
);
CREATE TRIGGER trg_append_only BEFORE UPDATE OR DELETE ON firm_status_history
  FOR EACH ROW EXECUTE FUNCTION ctl_append_only();

-- Business contacts the firm gave Miaki (admin, billing). Not firm clients.
CREATE TABLE firm_contact (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  firm_id     uuid        NOT NULL REFERENCES firm (id),
  kind        text        NOT NULL CHECK (kind IN ('first_admin', 'billing', 'technical', 'signatory')),
  full_name   text        NOT NULL,
  email       text        NOT NULL,
  phone       text,
  active      boolean     NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_firm_contact ON firm_contact (firm_id, kind);

-- Setup progress from flags only; Miaki cannot see what the firm configured.
CREATE TABLE firm_setup_flag (
  firm_id   uuid        NOT NULL REFERENCES firm (id),
  flag_code text        NOT NULL,          -- 'branding_set', 'first_users_invited', 'matter_setup_done'
  done_at   timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (firm_id, flag_code)
);

-- ---------------------------------------------------------------------------
-- Tenant placement = the shard map. The router reads this (cached) to send a
-- request for <firm>.legalops.example to the right region, cluster and schema.
-- ---------------------------------------------------------------------------
CREATE TABLE db_cluster (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  code          text        NOT NULL UNIQUE,           -- 'bd-dhaka-pool-01', 'sg-ent-acme'
  region        text        NOT NULL,
  tier          text        NOT NULL CHECK (tier IN ('shared', 'dedicated')),
  engine        text        NOT NULL DEFAULT 'postgresql-18',
  citus_enabled boolean     NOT NULL DEFAULT false,    -- schema-based sharding cluster
  endpoint_ref  text        NOT NULL,                  -- secret manager path, not a connection string
  max_tenants   integer,
  status        text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'draining', 'retired')),
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE tenant_placement (
  firm_id           uuid        PRIMARY KEY REFERENCES firm (id),
  region            text        NOT NULL,              -- fixed at onboarding
  cluster_id        uuid        NOT NULL REFERENCES db_cluster (id),
  database_name     text        NOT NULL,
  schema_name       text        NOT NULL,              -- firm_<code>
  storage_bucket    text        NOT NULL,              -- private bucket per firm
  kms_key_ref       text        NOT NULL,              -- per-firm key; destroyed at close (crypto-shred)
  portal_host       text        NOT NULL UNIQUE,       -- <firm>.legalops.example
  custom_domain     text        UNIQUE,
  domain_verified_at timestamptz,
  schema_version    text,                              -- last migration applied to this tenant
  placement_version integer     NOT NULL DEFAULT 1,    -- bumped on a move; routers re-read
  read_only         boolean     NOT NULL DEFAULT false,-- set during a move and while suspended
  moved_at          timestamptz,
  updated_at        timestamptz NOT NULL DEFAULT now(),
  UNIQUE (cluster_id, database_name, schema_name)
);

-- Lock region after creation.
CREATE FUNCTION ctl_region_is_fixed() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.region IS DISTINCT FROM OLD.region THEN
    RAISE EXCEPTION 'The data region of a firm cannot change after creation';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_region_fixed BEFORE UPDATE ON tenant_placement
  FOR EACH ROW EXECUTE FUNCTION ctl_region_is_fixed();

-- Migration orchestration across every tenant schema (DBA, §9.3).
CREATE TABLE tenant_migration (
  id           uuid        PRIMARY KEY DEFAULT uuidv7(),
  firm_id      uuid        NOT NULL REFERENCES firm (id),
  version      text        NOT NULL,
  phase        text        NOT NULL CHECK (phase IN ('expand', 'backfill', 'contract')),
  status       text        NOT NULL CHECK (status IN ('pending', 'running', 'done', 'failed', 'skipped')),
  started_at   timestamptz,
  finished_at  timestamptz,
  error        text,
  UNIQUE (firm_id, version, phase)
);
CREATE INDEX ix_tenant_migration_status ON tenant_migration (version, status);

-- ---------------------------------------------------------------------------
-- Plans, modules, subscriptions
-- ---------------------------------------------------------------------------
CREATE TABLE plan (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  code             text        NOT NULL,             -- 'core', 'professional', 'enterprise'
  version          integer     NOT NULL DEFAULT 1,   -- existing firms keep terms until renewal
  name             text        NOT NULL,
  monthly_price    numeric(12,2) NOT NULL,
  currency         text        NOT NULL DEFAULT 'BDT',
  seats_included   integer     NOT NULL,
  storage_gb       integer     NOT NULL,
  ai_credits       integer     NOT NULL,
  effective_from   date        NOT NULL,
  retired_at       date,
  UNIQUE (code, version)
);

CREATE TABLE plan_module (
  plan_id     uuid NOT NULL REFERENCES plan (id),
  module_code text NOT NULL,                         -- 'crm_intake', 'matters', 'ai', 'knowledge', 'capacity',
  PRIMARY KEY (plan_id, module_code)                 -- 'client_portal', 'compliance', 'reporting'
);

CREATE TABLE addon (
  id          uuid          PRIMARY KEY DEFAULT uuidv7(),
  code        text          NOT NULL UNIQUE,
  name        text          NOT NULL,
  unit_price  numeric(12,2) NOT NULL,
  unit        text          NOT NULL               -- 'seat', '10gb', '1000_ai_credits'
);

CREATE TABLE subscription (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  firm_id       uuid        NOT NULL REFERENCES firm (id),
  plan_id       uuid        NOT NULL REFERENCES plan (id),
  staff_seats   integer     NOT NULL,
  addons        jsonb       NOT NULL DEFAULT '[]',
  starts_on     date        NOT NULL,
  renews_on     date        NOT NULL,
  ended_on      date,
  status        text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'scheduled', 'ended')),
  created_at    timestamptz NOT NULL DEFAULT now(),
  created_by    uuid
);
CREATE UNIQUE INDEX ux_subscription_active ON subscription (firm_id) WHERE status = 'active';

CREATE TABLE firm_module (
  firm_id     uuid        NOT NULL REFERENCES firm (id),
  module_code text        NOT NULL,
  enabled     boolean     NOT NULL,                  -- off = hidden; the firm's data is kept
  changed_by  uuid,
  changed_at  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (firm_id, module_code)
);

-- Usage TOTALS pushed by each firm cell (seats, storage, AI credits). No content.
CREATE TABLE usage_daily (
  firm_id         uuid    NOT NULL REFERENCES firm (id),
  usage_date      date    NOT NULL,
  staff_seats     integer NOT NULL,
  portal_users    integer NOT NULL,
  storage_bytes   bigint  NOT NULL,
  ai_credits_used numeric(12,3) NOT NULL,
  PRIMARY KEY (firm_id, usage_date)
);

-- ---------------------------------------------------------------------------
-- Billing (Miaki bills the firm, never the firm's clients)
-- ---------------------------------------------------------------------------
CREATE TABLE invoice (
  id           uuid          PRIMARY KEY DEFAULT uuidv7(),
  invoice_no   text          NOT NULL UNIQUE,         -- INV-2026-0132
  firm_id      uuid          NOT NULL REFERENCES firm (id),
  period_start date          NOT NULL,
  period_end   date          NOT NULL,
  amount       numeric(12,2) NOT NULL,
  tax_amount   numeric(12,2) NOT NULL DEFAULT 0,
  currency     text          NOT NULL DEFAULT 'BDT',
  status       text          NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'issued', 'paid', 'overdue', 'void')),
  issued_on    date,
  due_on       date,
  paid_on      date,
  firm_tax_ref text,                                  -- BIN shown on the invoice
  created_at   timestamptz   NOT NULL DEFAULT now()
);
CREATE INDEX ix_invoice_firm ON invoice (firm_id, issued_on DESC);
CREATE INDEX ix_invoice_open ON invoice (due_on) WHERE status IN ('issued', 'overdue');

CREATE TABLE invoice_line (
  id          uuid          PRIMARY KEY DEFAULT uuidv7(),
  invoice_id  uuid          NOT NULL REFERENCES invoice (id),
  description text          NOT NULL,
  quantity    numeric(12,2) NOT NULL,
  unit_price  numeric(12,2) NOT NULL,
  amount      numeric(12,2) NOT NULL
);

CREATE TABLE payment (
  id          uuid          PRIMARY KEY DEFAULT uuidv7(),
  invoice_id  uuid          NOT NULL REFERENCES invoice (id),
  amount      numeric(12,2) NOT NULL CHECK (amount > 0),
  method      text          NOT NULL CHECK (method IN ('bank_transfer', 'cheque', 'card', 'mobile_banking', 'other')),
  reference   text,
  received_on date          NOT NULL,
  recorded_by uuid          NOT NULL,
  recorded_at timestamptz   NOT NULL DEFAULT now()
);

-- Collection: reminders on due date, day 3, day 7; suspension review on day 15.
CREATE TABLE dunning_event (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  invoice_id  uuid        NOT NULL REFERENCES invoice (id),
  kind        text        NOT NULL CHECK (kind IN ('due_reminder', 'day3_reminder', 'day7_reminder', 'suspension_review')),
  sent_at     timestamptz NOT NULL DEFAULT now(),
  UNIQUE (invoice_id, kind)
);

-- ---------------------------------------------------------------------------
-- Miaki staff, roles, four-eyes approvals
-- ---------------------------------------------------------------------------
CREATE TABLE staff (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  email         text        NOT NULL,
  full_name     text        NOT NULL,
  status        text        NOT NULL DEFAULT 'invited' CHECK (status IN ('invited', 'active', 'disabled')),
  sso_subject   text,
  mfa_enrolled  boolean     NOT NULL DEFAULT false,   -- MFA required for every Miaki account
  last_login_at timestamptz,
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX ux_staff_email ON staff (lower(email));

-- No role can carry a "firm content" permission: there is no such permission code.
CREATE TABLE staff_role (
  staff_id   uuid        NOT NULL REFERENCES staff (id),
  role_code  text        NOT NULL CHECK (role_code IN ('owner', 'support_lead', 'support_agent',
                                                       'onboarding_manager', 'billing', 'engineering')),
  granted_by uuid,
  granted_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (staff_id, role_code)
);

ALTER TABLE firm ADD CONSTRAINT fk_firm_owner FOREIGN KEY (account_owner_id) REFERENCES staff (id);

CREATE TABLE approval (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  request_type  text        NOT NULL CHECK (request_type IN ('suspend_firm', 'offboard_firm', 'role_change',
                                                             'send_audit_to_firm', 'extend_trial')),
  firm_id       uuid        REFERENCES firm (id),
  payload       jsonb       NOT NULL DEFAULT '{}',
  reason        text        NOT NULL,
  requested_by  uuid        NOT NULL REFERENCES staff (id),
  requested_at  timestamptz NOT NULL DEFAULT now(),
  status        text        NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'declined', 'cancelled')),
  decided_by    uuid        REFERENCES staff (id),
  decided_at    timestamptz,
  decision_note text,
  CONSTRAINT ck_approval_four_eyes CHECK (decided_by IS NULL OR decided_by <> requested_by),
  CONSTRAINT ck_approval_decline_reason CHECK (status <> 'declined' OR decision_note IS NOT NULL)
);
CREATE INDEX ix_approval_pending ON approval (requested_at) WHERE status = 'pending';

-- ---------------------------------------------------------------------------
-- Support: tickets, chats, phone calls. Firm users are referenced by an opaque
-- id plus the name/email they chose to share. Attachments must be redacted.
-- ---------------------------------------------------------------------------
CREATE TABLE ticket (
  id                  uuid        PRIMARY KEY DEFAULT uuidv7(),
  ticket_no           text        NOT NULL UNIQUE,     -- TCK-2045
  firm_id             uuid        NOT NULL REFERENCES firm (id),
  channel             text        NOT NULL CHECK (channel IN ('ticket', 'chat', 'phone')),
  priority            text        NOT NULL CHECK (priority IN ('p1', 'p2', 'p3', 'p4')),
  category            text,
  subject             text        NOT NULL,
  status              text        NOT NULL DEFAULT 'new'
                      CHECK (status IN ('new', 'open', 'waiting_on_firm', 'escalated', 'resolved', 'closed')),
  requester_ref       uuid,                            -- firm user id (opaque to Miaki)
  requester_name      text,
  requester_email     text,
  assignee_id         uuid        REFERENCES staff (id),
  first_response_due  timestamptz NOT NULL,            -- P1 1h, P2 4 business h, P3 1 business day, P4 3 business days
  first_responded_at  timestamptz,
  resolved_at         timestamptz,
  resolution_summary  text,
  closed_at           timestamptz,                     -- 5 days after resolve
  source_chat_id      uuid,
  created_at          timestamptz NOT NULL DEFAULT now(),
  updated_at          timestamptz NOT NULL DEFAULT now(),
  row_version         integer     NOT NULL DEFAULT 1,
  CHECK (status <> 'resolved' OR resolution_summary IS NOT NULL)
);
CREATE INDEX ix_ticket_queue ON ticket (status, priority, first_response_due) WHERE status NOT IN ('resolved', 'closed');
CREATE INDEX ix_ticket_firm  ON ticket (firm_id, created_at DESC);
CREATE TRIGGER trg_touch BEFORE UPDATE ON ticket FOR EACH ROW EXECUTE FUNCTION ctl_touch();

CREATE TABLE ticket_message (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  ticket_id   uuid        NOT NULL REFERENCES ticket (id),
  author_type text        NOT NULL CHECK (author_type IN ('firm_user', 'staff', 'system')),
  author_ref  uuid,
  body        text        NOT NULL,
  is_internal boolean     NOT NULL DEFAULT false,      -- internal note, never shown to the firm
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_ticket_message ON ticket_message (ticket_id, created_at);

CREATE TABLE ticket_attachment (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  ticket_id     uuid        NOT NULL REFERENCES ticket (id),
  storage_ref   text        NOT NULL,                  -- Miaki support bucket, not the firm's
  filename      text        NOT NULL,
  redaction_ack boolean     NOT NULL,                  -- firm user confirmed client details were removed
  created_at    timestamptz NOT NULL DEFAULT now(),
  CHECK (redaction_ack)
);

-- Diagnostics the firm chose to share: error reference ids, never content.
CREATE TABLE ticket_diagnostic (
  id         uuid        PRIMARY KEY DEFAULT uuidv7(),
  ticket_id  uuid        NOT NULL REFERENCES ticket (id),
  error_ref  text        NOT NULL,
  component  text,
  occurred_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE ticket_escalation (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  ticket_id     uuid        NOT NULL REFERENCES ticket (id),
  severity      text        NOT NULL,
  what_needed   text        NOT NULL,
  external_ref  text,                                  -- engineering issue id
  escalated_by  uuid        NOT NULL REFERENCES staff (id),
  escalated_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE chat (
  id                 uuid        PRIMARY KEY DEFAULT uuidv7(),
  chat_no            text        NOT NULL UNIQUE,      -- CHT-0861
  firm_id            uuid        NOT NULL REFERENCES firm (id),
  requester_ref      uuid,
  requester_name     text,
  agent_id           uuid        REFERENCES staff (id),
  status             text        NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting', 'active', 'ended', 'converted')),
  started_at         timestamptz NOT NULL DEFAULT now(),
  ended_at           timestamptz,
  rating             smallint    CHECK (rating BETWEEN 1 AND 5),
  converted_ticket_id uuid       REFERENCES ticket (id)
);
CREATE INDEX ix_chat_live ON chat (status) WHERE status IN ('waiting', 'active');

CREATE TABLE chat_message (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  chat_id     uuid        NOT NULL REFERENCES chat (id),
  author_type text        NOT NULL CHECK (author_type IN ('firm_user', 'staff', 'system')),
  author_ref  uuid,
  body        text        NOT NULL,
  sent_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_chat_message ON chat_message (chat_id, sent_at);

CREATE TABLE phone_call (
  id         uuid        PRIMARY KEY DEFAULT uuidv7(),
  firm_id    uuid        NOT NULL REFERENCES firm (id),
  caller     text,
  duration_s integer,
  summary    text        NOT NULL,
  priority   text        CHECK (priority IN ('p1', 'p2', 'p3', 'p4')),
  outcome    text,
  ticket_id  uuid        REFERENCES ticket (id),
  logged_by  uuid        NOT NULL REFERENCES staff (id),
  logged_at  timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------------
-- Platform status (never names a firm), maintenance, announcements
-- ---------------------------------------------------------------------------
CREATE TABLE platform_component (
  code       text        PRIMARY KEY,                  -- 'workspace', 'client_portal', 'ai', 'search', 'email'
  name       text        NOT NULL,
  status     text        NOT NULL DEFAULT 'operational'
             CHECK (status IN ('operational', 'degraded', 'partial_outage', 'major_outage', 'maintenance')),
  message    text,
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid
);

CREATE TABLE incident (
  id           uuid        PRIMARY KEY DEFAULT uuidv7(),
  kind         text        NOT NULL CHECK (kind IN ('incident', 'maintenance')),
  title        text        NOT NULL,
  components   text[]      NOT NULL,
  starts_at    timestamptz NOT NULL,
  ends_at      timestamptz,
  status       text        NOT NULL CHECK (status IN ('scheduled', 'investigating', 'monitoring', 'resolved', 'completed')),
  public_note  text,
  created_by   uuid        NOT NULL REFERENCES staff (id),
  created_at   timestamptz NOT NULL DEFAULT now(),
  -- maintenance is announced at least 72 hours ahead
  CHECK (kind <> 'maintenance' OR starts_at >= created_at + interval '72 hours')
);

CREATE TABLE announcement (
  id         uuid        PRIMARY KEY DEFAULT uuidv7(),
  title      text        NOT NULL,
  message    text        NOT NULL,
  audience   jsonb       NOT NULL DEFAULT '{"all":true}',   -- by plan or region, never a single named firm in public text
  kind       text        NOT NULL CHECK (kind IN ('info', 'maintenance', 'feature', 'security')),
  publish_at timestamptz NOT NULL,
  expires_at timestamptz,
  created_by uuid        NOT NULL REFERENCES staff (id),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Offboarding: 30 days to export inside the portal, then delete data and backups,
-- issue a deletion certificate.
CREATE TABLE offboarding (
  firm_id            uuid        PRIMARY KEY REFERENCES firm (id),
  started_at         timestamptz NOT NULL DEFAULT now(),
  export_deadline    date        NOT NULL,
  deletion_due       date        NOT NULL,
  schema_dropped_at  timestamptz,
  key_destroyed_at   timestamptz,                      -- crypto-shred makes backups unreadable
  certificate_ref    text,
  approval_id        uuid        NOT NULL REFERENCES approval (id)
);

-- Console audit (append-only, monthly partitions). A firm can request the
-- entries about its own account.
CREATE TABLE audit_event (
  id          uuid        NOT NULL DEFAULT uuidv7(),
  occurred_at timestamptz NOT NULL DEFAULT now(),
  staff_id    uuid,
  action      text        NOT NULL,
  firm_id     uuid,
  entity_type text        NOT NULL,
  entity_id   uuid,
  summary     text        NOT NULL,
  before_data jsonb,
  after_data  jsonb,
  ip          inet,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);
CREATE TABLE audit_event_default PARTITION OF audit_event DEFAULT;
CREATE INDEX ix_ctl_audit_firm  ON audit_event (firm_id, occurred_at DESC);
CREATE INDEX ix_ctl_audit_staff ON audit_event (staff_id, occurred_at DESC);
CREATE TRIGGER trg_append_only BEFORE UPDATE OR DELETE ON audit_event
  FOR EACH ROW EXECUTE FUNCTION ctl_append_only();
