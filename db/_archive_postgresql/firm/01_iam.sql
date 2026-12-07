-- =============================================================================
-- FIRM SCHEMA · 01 · Identity, roles and approvals (shared RBAC)
-- Staff, client portal users, external specialists and auditors share one user
-- table (SRS 2.1 "User" with type). Requirements: SEC-AUTH-001..010, FR-100..102.
-- Miaki staff are NOT here: they live in the control plane and have no account
-- in any firm schema (DESIGN_GUIDE §6.3).
-- =============================================================================

CREATE TABLE iam_user (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_type         text        NOT NULL CHECK (user_type IN ('staff', 'client', 'external', 'auditor')),
  status            text        NOT NULL DEFAULT 'invited'
                    CHECK (status IN ('invited', 'active', 'locked', 'disabled')),
  full_name         text        NOT NULL,
  email             text        NOT NULL,
  phone             text,
  designation       text,
  avatar_ref        text,                  -- object storage key
  auth_method       text        NOT NULL DEFAULT 'password' CHECK (auth_method IN ('password', 'sso')),
  sso_subject       text,
  mfa_required      boolean     NOT NULL DEFAULT true,
  timezone          text,                  -- null = firm timezone
  locale            text,
  access_expires_at timestamptz,           -- time-bound access for external specialists / auditors (R11, R12)
  last_login_at     timestamptz,
  disabled_at       timestamptz,
  disabled_reason   text,
  created_at        timestamptz NOT NULL DEFAULT now(),
  created_by        uuid,
  updated_at        timestamptz NOT NULL DEFAULT now(),
  updated_by        uuid,
  row_version       integer     NOT NULL DEFAULT 1,
  archived_at       timestamptz,
  archived_by       uuid,
  archive_reason    text,
  CONSTRAINT ck_iam_user_email CHECK (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$')  -- DATA-005
);
CREATE UNIQUE INDEX ux_iam_user_email ON iam_user (lower(email));
CREATE UNIQUE INDEX ux_iam_user_sso   ON iam_user (sso_subject) WHERE sso_subject IS NOT NULL;
CREATE INDEX ix_iam_user_type_status  ON iam_user (user_type, status);
SELECT sys_attach_std_triggers('iam_user');

-- Password credential (local sign-in). Separate table: narrower grants.
CREATE TABLE iam_credential (
  user_id             uuid        PRIMARY KEY REFERENCES iam_user (id),
  password_hash       text        NOT NULL,           -- argon2id
  password_changed_at timestamptz NOT NULL DEFAULT now(),
  must_change         boolean     NOT NULL DEFAULT false,
  failed_attempts     smallint    NOT NULL DEFAULT 0,
  locked_until        timestamptz,
  updated_at          timestamptz NOT NULL DEFAULT now(),
  row_version         integer     NOT NULL DEFAULT 1
);
CREATE TRIGGER trg_touch BEFORE UPDATE ON iam_credential FOR EACH ROW EXECUTE FUNCTION sys_touch();

CREATE TABLE iam_mfa_factor (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_id       uuid        NOT NULL REFERENCES iam_user (id),
  factor_type   text        NOT NULL CHECK (factor_type IN ('totp', 'webauthn')),
  label         text,
  secret_enc    bytea       NOT NULL,                  -- encrypted with the firm's KMS key
  key_ref       text        NOT NULL,                  -- KMS key version used
  verified_at   timestamptz,
  last_used_at  timestamptz,
  disabled_at   timestamptz,
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_iam_mfa_user ON iam_mfa_factor (user_id) WHERE disabled_at IS NULL;

CREATE TABLE iam_backup_code (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_id     uuid        NOT NULL REFERENCES iam_user (id),
  code_hash   text        NOT NULL,
  used_at     timestamptz,                            -- single use
  created_at  timestamptz NOT NULL DEFAULT now(),
  UNIQUE (user_id, code_hash)
);

CREATE TABLE iam_session (
  id                  uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_id             uuid        NOT NULL REFERENCES iam_user (id),
  token_hash          text        NOT NULL UNIQUE,    -- SHA-256 of the cookie token; the token itself is never stored
  portal              text        NOT NULL DEFAULT 'workspace' CHECK (portal IN ('workspace', 'client_portal')),
  created_at          timestamptz NOT NULL DEFAULT now(),
  mfa_verified_at     timestamptz,
  last_seen_at        timestamptz NOT NULL DEFAULT now(),
  idle_expires_at     timestamptz NOT NULL,           -- SEC-AUTH-007
  absolute_expires_at timestamptz NOT NULL,
  revoked_at          timestamptz,                    -- "sign everyone out", user disabled
  revoke_reason       text,
  ip                  inet,
  user_agent          text
);
CREATE INDEX ix_iam_session_user_live ON iam_session (user_id) WHERE revoked_at IS NULL;
CREATE INDEX ix_iam_session_expiry    ON iam_session (absolute_expires_at);

-- Sign-in attempts and security events (REP-09). High volume → monthly partitions.
CREATE TABLE iam_login_event (
  id            uuid        NOT NULL DEFAULT uuidv7(),
  occurred_at   timestamptz NOT NULL DEFAULT now(),
  user_id       uuid,                                  -- null when the email matched nobody
  email_tried   text,
  portal        text        NOT NULL CHECK (portal IN ('workspace', 'client_portal')),
  outcome       text        NOT NULL CHECK (outcome IN ('success', 'bad_credentials', 'locked', 'mfa_success',
                                                        'mfa_failed', 'backup_code_used', 'sso_success', 'sso_failed',
                                                        'password_reset_requested', 'password_reset_done', 'unlocked')),
  ip            inet,
  user_agent    text,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);
CREATE TABLE iam_login_event_default PARTITION OF iam_login_event DEFAULT;
CREATE INDEX ix_iam_login_user ON iam_login_event (user_id, occurred_at DESC);
SELECT sys_make_append_only('iam_login_event');

-- Invites for staff and client users. Link valid 7 days, single use; resending
-- revokes the previous invite (screen #invite-accept, #portal-invite).
CREATE TABLE iam_invite (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_id       uuid        NOT NULL REFERENCES iam_user (id),
  audience      text        NOT NULL CHECK (audience IN ('workspace', 'client_portal')),
  token_hash    text        NOT NULL UNIQUE,
  prefill       jsonb       NOT NULL DEFAULT '{}',    -- designation, practice area, seniority, start date, capacity
  expires_at    timestamptz NOT NULL,
  accepted_at   timestamptz,
  revoked_at    timestamptz,
  approval_id   uuid        ,                          -- → wf_approval_request when a 2nd admin must approve (FR-102)
  invited_by    uuid,
  invited_by_type text      NOT NULL DEFAULT 'staff' CHECK (invited_by_type IN ('staff', 'client_admin')),
  created_at    timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX ux_iam_invite_open ON iam_invite (user_id) WHERE accepted_at IS NULL AND revoked_at IS NULL;

-- Roles are firm-configurable; permission codes are defined by the product
-- (code catalogue, docs/database/DATABASE_DESIGN.md §7.2).
CREATE TABLE iam_role (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  code           text        NOT NULL UNIQUE,           -- 'management', 'lead_counsel', 'client_admin'
  name           text        NOT NULL,
  audience       text        NOT NULL CHECK (audience IN ('staff', 'client', 'external', 'auditor')),
  is_system      boolean     NOT NULL DEFAULT false,    -- shipped in the starter pack, cannot be removed
  is_privileged  boolean     NOT NULL DEFAULT false,    -- change needs a second admin (FR-102)
  description    text,
  created_at     timestamptz NOT NULL DEFAULT now(),
  created_by     uuid,
  updated_at     timestamptz NOT NULL DEFAULT now(),
  updated_by     uuid,
  row_version    integer     NOT NULL DEFAULT 1,
  archived_at    timestamptz,
  archived_by    uuid,
  archive_reason text
);
SELECT sys_attach_std_triggers('iam_role');

CREATE TABLE iam_role_permission (
  role_id         uuid  NOT NULL REFERENCES iam_role (id),
  permission_code text  NOT NULL,                       -- 'matter.read', 'ai.approve', 'client_update.send'
  scope           text  NOT NULL DEFAULT 'assigned'
                  CHECK (scope IN ('none', 'own', 'assigned', 'client_owned', 'practice_area', 'firm')),
  PRIMARY KEY (role_id, permission_code)
);

CREATE TABLE iam_user_role (
  id            uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_id       uuid        NOT NULL REFERENCES iam_user (id),
  role_id       uuid        NOT NULL REFERENCES iam_role (id),
  scope_type    text        NOT NULL DEFAULT 'firm' CHECK (scope_type IN ('firm', 'practice_area', 'client', 'matter')),
  scope_id      uuid,                                    -- null when scope_type = 'firm'
  granted_by    uuid,
  granted_at    timestamptz NOT NULL DEFAULT now(),
  approval_id   uuid,                                    -- → wf_approval_request (privileged roles)
  revoked_at    timestamptz,
  revoked_by    uuid,
  revoke_reason text,
  CHECK ((scope_type = 'firm') = (scope_id IS NULL))
);
CREATE UNIQUE INDEX ux_iam_user_role_active
  ON iam_user_role (user_id, role_id, scope_type, coalesce(scope_id, '00000000-0000-0000-0000-000000000000'::uuid))
  WHERE revoked_at IS NULL;
CREATE INDEX ix_iam_user_role_user ON iam_user_role (user_id) WHERE revoked_at IS NULL;

-- Per-user preferences: notification channel, dashboard view, AI default instructions.
CREATE TABLE user_preference (
  user_id     uuid        NOT NULL REFERENCES iam_user (id),
  pref_key    text        NOT NULL,                      -- 'ai.default_instructions', 'dashboard.view_as'
  value       jsonb       NOT NULL,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, pref_key)
);

-- Four-eyes approvals inside the firm: privileged role changes and invites
-- (FR-102), access requests to restricted records, deletion runs, knowledge review.
CREATE TABLE wf_approval_request (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  request_type   text        NOT NULL,   -- 'role_change', 'privileged_invite', 'access_request', 'retention_run'
  subject_type   text        NOT NULL,
  subject_id     uuid        NOT NULL,
  payload        jsonb       NOT NULL DEFAULT '{}',
  reason         text        NOT NULL,
  requested_by   uuid        NOT NULL,
  requested_at   timestamptz NOT NULL DEFAULT now(),
  approver_rule  jsonb,                  -- who may decide, e.g. {"role":"system_admin"} or {"matter_lead":true}
  status         text        NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending', 'approved', 'declined', 'cancelled', 'expired')),
  decided_by     uuid,
  decided_at     timestamptz,
  decision_note  text,
  expires_at     timestamptz,
  CONSTRAINT ck_wf_no_self_approval CHECK (decided_by IS NULL OR decided_by <> requested_by),
  CONSTRAINT ck_wf_decline_reason   CHECK (status <> 'declined' OR decision_note IS NOT NULL)
);
CREATE INDEX ix_wf_approval_pending ON wf_approval_request (request_type, requested_at) WHERE status = 'pending';
CREATE INDEX ix_wf_approval_subject ON wf_approval_request (subject_type, subject_id);
