-- =============================================================================
-- FIRM DATABASE · 01 · Identity, roles and approvals (shared RBAC)
-- Staff, client portal users, external specialists and auditors share one user
-- table (SRS 2.1 "User" with type). Requirements: SEC-AUTH-001..010, FR-100..102.
-- Miaki staff are NOT here: they live in the control plane and have no account
-- in any firm database (DESIGN_GUIDE §6.3).
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE iam_user (
  id                BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_type         VARCHAR(64)   NOT NULL CHECK (user_type IN ('staff', 'client', 'external', 'auditor')),
  status            VARCHAR(64)   NOT NULL DEFAULT 'invited'
                    CHECK (status IN ('invited', 'active', 'locked', 'disabled')),
  full_name         VARCHAR(300)  NOT NULL,
  email             VARCHAR(320)  NOT NULL,
  phone             VARCHAR(40),
  designation       VARCHAR(300),
  avatar_ref        VARCHAR(255),                  -- object storage key
  auth_method       VARCHAR(64)   NOT NULL DEFAULT 'password' CHECK (auth_method IN ('password', 'sso')),
  sso_subject       VARCHAR(255),
  mfa_required      BOOLEAN       NOT NULL DEFAULT true,
  timezone          VARCHAR(64),                  -- null = firm timezone
  locale            VARCHAR(64),
  access_expires_at DATETIME(6),           -- time-bound access for external specialists / auditors (R11, R12)
  last_login_at     DATETIME(6),
  disabled_at       DATETIME(6),
  disabled_reason   VARCHAR(1000),
  created_at        DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16),
  updated_at        DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by        BINARY(16),
  row_version       INTEGER       NOT NULL DEFAULT 1,
  archived_at       DATETIME(6),
  archived_by       BINARY(16),
  archive_reason    VARCHAR(1000),
  CONSTRAINT ck_iam_user_email CHECK (REGEXP_LIKE(email, '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$'))  -- DATA-005
);
CREATE UNIQUE INDEX ux_iam_user_email ON iam_user (email);
CREATE UNIQUE INDEX ux_iam_user_sso   ON iam_user (sso_subject);   -- NULLs never collide
CREATE INDEX ix_iam_user_type_status  ON iam_user (user_type, status);
CREATE TRIGGER iam_user_no_delete BEFORE DELETE ON iam_user FOR EACH ROW CALL sys_forbid_delete('iam_user');

-- Password credential (local sign-in). Separate table: narrower grants.
CREATE TABLE iam_credential (
  user_id             BINARY(16)   PRIMARY KEY,
  password_hash       VARCHAR(255) NOT NULL,           -- argon2id
  password_changed_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  must_change         BOOLEAN      NOT NULL DEFAULT false,
  failed_attempts     SMALLINT     NOT NULL DEFAULT 0,
  locked_until        DATETIME(6),
  updated_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  row_version         INTEGER      NOT NULL DEFAULT 1,
  FOREIGN KEY (user_id) REFERENCES iam_user (id)
);

CREATE TABLE iam_mfa_factor (
  id           BINARY(16)      PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id      BINARY(16)      NOT NULL,
  factor_type  VARCHAR(64)     NOT NULL CHECK (factor_type IN ('totp', 'webauthn')),
  label        VARCHAR(300),
  secret_enc   VARBINARY(4096) NOT NULL,                  -- encrypted with the firm's KMS key
  key_ref      VARCHAR(255)    NOT NULL,                  -- KMS key version used
  verified_at  DATETIME(6),
  last_used_at DATETIME(6),
  disabled_at  DATETIME(6),
  created_at   DATETIME(6)     NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (user_id) REFERENCES iam_user (id)
);
CREATE INDEX ix_iam_mfa_user ON iam_mfa_factor (user_id);

CREATE TABLE iam_backup_code (
  id         BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id    BINARY(16)   NOT NULL,
  code_hash  VARCHAR(255) NOT NULL,
  used_at    DATETIME(6),                            -- single use
  created_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  UNIQUE (user_id, code_hash),
  FOREIGN KEY (user_id) REFERENCES iam_user (id)
);

CREATE TABLE iam_session (
  id                  BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id             BINARY(16)    NOT NULL,
  token_hash          VARCHAR(255)  NOT NULL UNIQUE,    -- SHA-256 of the cookie token; the token itself is never stored
  portal              VARCHAR(64)   NOT NULL DEFAULT 'workspace' CHECK (portal IN ('workspace', 'client_portal')),
  created_at          DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  mfa_verified_at     DATETIME(6),
  persistent          BOOLEAN       NOT NULL DEFAULT false,  -- "keep me signed in": no idle timeout, lives until absolute_expires_at
  last_seen_at        DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  idle_expires_at     DATETIME(6)   NOT NULL,           -- SEC-AUTH-007
  absolute_expires_at DATETIME(6)   NOT NULL,
  revoked_at          DATETIME(6),                    -- "sign everyone out", user disabled
  revoke_reason       VARCHAR(1000),
  ip                  VARCHAR(45),
  user_agent          TEXT,
  FOREIGN KEY (user_id) REFERENCES iam_user (id)
);
CREATE INDEX ix_iam_session_user_live ON iam_session (user_id);
CREATE INDEX ix_iam_session_expiry    ON iam_session (absolute_expires_at);

-- Sign-in attempts and security events (REP-09). High volume → monthly partitions.
CREATE TABLE iam_login_event (
  id          BINARY(16)   NOT NULL DEFAULT (UUID_TO_BIN(UUID(), 1)),
  occurred_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  user_id     BINARY(16),                                  -- null when the email matched nobody
  email_tried VARCHAR(320),
  portal      VARCHAR(64)  NOT NULL CHECK (portal IN ('workspace', 'client_portal')),
  outcome     VARCHAR(64)  NOT NULL CHECK (outcome IN ('success', 'bad_credentials', 'locked', 'mfa_success',
                                                        'mfa_failed', 'backup_code_used', 'sso_success', 'sso_failed',
                                                        'password_reset_requested', 'password_reset_done', 'unlocked')),
  ip          VARCHAR(45),
  user_agent  TEXT,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE COLUMNS (occurred_at) (PARTITION pmax VALUES LESS THAN (MAXVALUE));
CREATE INDEX ix_iam_login_user ON iam_login_event (user_id, occurred_at DESC);
CREATE TRIGGER iam_login_event_no_update BEFORE UPDATE ON iam_login_event FOR EACH ROW CALL sys_append_only('iam_login_event');
CREATE TRIGGER iam_login_event_no_delete BEFORE DELETE ON iam_login_event FOR EACH ROW CALL sys_append_only('iam_login_event');

-- Invites for staff and client users. Link valid 7 days, single use; resending
-- revokes the previous invite (screen #invite-accept, #portal-invite).
CREATE TABLE iam_invite (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id         BINARY(16)   NOT NULL,
  audience        VARCHAR(64)  NOT NULL CHECK (audience IN ('workspace', 'client_portal')),
  token_hash      VARCHAR(255) NOT NULL UNIQUE,
  prefill         JSON         NOT NULL DEFAULT (JSON_OBJECT()),    -- designation, practice area, seniority, start date, capacity
  expires_at      DATETIME(6)  NOT NULL,
  accepted_at     DATETIME(6),
  revoked_at      DATETIME(6),
  approval_id     BINARY(16),                          -- → wf_approval_request when a 2nd admin must approve (FR-102)
  invited_by      BINARY(16),
  invited_by_type VARCHAR(64)  NOT NULL DEFAULT 'staff' CHECK (invited_by_type IN ('staff', 'client_admin')),
  created_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  open_key        TINYINT      AS (IF(accepted_at IS NULL AND revoked_at IS NULL, 1, NULL)) VIRTUAL,
  FOREIGN KEY (user_id) REFERENCES iam_user (id)
);
CREATE UNIQUE INDEX ux_iam_invite_open ON iam_invite (user_id, open_key);   -- one open invite per user

-- Roles are firm-configurable; permission codes are defined by the product
-- (code catalogue, docs/database/DATABASE_DESIGN.md §7.2).
CREATE TABLE iam_role (
  id             BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  code           VARCHAR(64)   NOT NULL UNIQUE,           -- 'management', 'lead_counsel', 'client_admin'
  name           VARCHAR(300)  NOT NULL,
  audience       VARCHAR(64)   NOT NULL CHECK (audience IN ('staff', 'client', 'external', 'auditor')),
  is_system      BOOLEAN       NOT NULL DEFAULT false,    -- shipped in the starter pack, cannot be removed
  is_privileged  BOOLEAN       NOT NULL DEFAULT false,    -- change needs a second admin (FR-102)
  description    TEXT,
  created_at     DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by     BINARY(16),
  updated_at     DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by     BINARY(16),
  row_version    INTEGER       NOT NULL DEFAULT 1,
  archived_at    DATETIME(6),
  archived_by    BINARY(16),
  archive_reason VARCHAR(1000)
);
CREATE TRIGGER iam_role_no_delete BEFORE DELETE ON iam_role FOR EACH ROW CALL sys_forbid_delete('iam_role');

-- Permission catalogue (SRS §3.2 baseline matrix, "area.level"). Data, not code: a firm can add rows.
-- default_scope is the reach given when a permission is ticked for one person (iam_user_permission).
CREATE TABLE iam_permission (
  code          VARCHAR(100)  PRIMARY KEY,                  -- 'matter.read', 'ai.approve', 'user.manage'
  label         VARCHAR(200)  NOT NULL,
  area          VARCHAR(64)   NOT NULL,                     -- crm | matter | ai | knowledge | capacity | compliance | reports | admin
  description   VARCHAR(500),
  default_scope VARCHAR(64)   NOT NULL DEFAULT 'assigned'
                CHECK (default_scope IN ('none', 'own', 'assigned', 'client_owned', 'practice_area', 'firm')),
  is_privileged BOOLEAN       NOT NULL DEFAULT false,       -- giving it needs a second administrator (FR-102)
  sort          INTEGER       NOT NULL DEFAULT 0,
  archived_at   DATETIME(6)
);

CREATE TABLE iam_role_permission (
  role_id         BINARY(16)   NOT NULL,
  permission_code VARCHAR(100) NOT NULL,                       -- 'matter.read', 'ai.approve', 'client_update.send'
  scope           VARCHAR(64)  NOT NULL DEFAULT 'assigned'
                  CHECK (scope IN ('none', 'own', 'assigned', 'client_owned', 'practice_area', 'firm')),
  PRIMARY KEY (role_id, permission_code),
  FOREIGN KEY (role_id) REFERENCES iam_role (id),
  FOREIGN KEY (permission_code) REFERENCES iam_permission (code)
);

CREATE TABLE iam_user_role (
  id            BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id       BINARY(16)    NOT NULL,
  role_id       BINARY(16)    NOT NULL,
  scope_type    VARCHAR(64)   NOT NULL DEFAULT 'firm' CHECK (scope_type IN ('firm', 'practice_area', 'client', 'matter')),
  scope_id      BINARY(16),                                    -- null when scope_type = 'firm'
  granted_by    BINARY(16),
  granted_at    DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  approval_id   BINARY(16),                                    -- → wf_approval_request (privileged roles)
  revoked_at    DATETIME(6),
  revoked_by    BINARY(16),
  revoke_reason VARCHAR(1000),
  scope_key     BINARY(16)    AS (COALESCE(scope_id, 0x00000000000000000000000000000000)) VIRTUAL,
  active_key    TINYINT       AS (IF(revoked_at IS NULL, 1, NULL)) VIRTUAL,
  CHECK ((scope_type = 'firm') = (scope_id IS NULL)),
  FOREIGN KEY (user_id) REFERENCES iam_user (id),
  FOREIGN KEY (role_id) REFERENCES iam_role (id)
);
CREATE UNIQUE INDEX ux_iam_user_role_active ON iam_user_role (user_id, role_id, scope_type, scope_key, active_key);
CREATE INDEX ix_iam_user_role_user ON iam_user_role (user_id);
CREATE TRIGGER iam_user_role_no_delete BEFORE DELETE ON iam_user_role FOR EACH ROW CALL sys_forbid_delete('iam_user_role');

-- One person's change on top of their roles: a grant adds a permission, a revoke removes one the
-- role gives. Effective permissions = role permissions + live grants − live revokes. Never deleted.
CREATE TABLE iam_user_permission (
  id              BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id         BINARY(16)    NOT NULL,
  permission_code VARCHAR(100)  NOT NULL,
  effect          VARCHAR(64)   NOT NULL CHECK (effect IN ('grant', 'revoke')),
  scope           VARCHAR(64)   NOT NULL DEFAULT 'assigned'
                  CHECK (scope IN ('none', 'own', 'assigned', 'client_owned', 'practice_area', 'firm')),
  granted_by      BINARY(16),
  granted_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  approval_id     BINARY(16),                                  -- → wf_approval_request (privileged permissions)
  revoked_at      DATETIME(6),
  revoked_by      BINARY(16),
  revoke_reason   VARCHAR(1000),
  active_key      TINYINT       AS (IF(revoked_at IS NULL, 1, NULL)) VIRTUAL,
  FOREIGN KEY (user_id) REFERENCES iam_user (id),
  FOREIGN KEY (permission_code) REFERENCES iam_permission (code)
);
CREATE UNIQUE INDEX ux_iam_user_permission_active ON iam_user_permission (user_id, permission_code, active_key);
CREATE TRIGGER iam_user_permission_no_delete BEFORE DELETE ON iam_user_permission FOR EACH ROW CALL sys_forbid_delete('iam_user_permission');

-- Per-user preferences: notification channel, dashboard view, AI default instructions.
CREATE TABLE user_preference (
  user_id    BINARY(16)  NOT NULL,
  pref_key   VARCHAR(64) NOT NULL,                      -- 'ai.default_instructions', 'dashboard.view_as'
  value      JSON        NOT NULL,
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (user_id, pref_key),
  FOREIGN KEY (user_id) REFERENCES iam_user (id)
);

-- Four-eyes approvals inside the firm: privileged role changes and invites
-- (FR-102), access requests to restricted records, deletion runs, knowledge review.
CREATE TABLE wf_approval_request (
  id            BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  request_type  VARCHAR(64)   NOT NULL,   -- 'role_change', 'privileged_invite', 'access_request', 'retention_run'
  subject_type  VARCHAR(64)   NOT NULL,
  subject_id    BINARY(16)    NOT NULL,
  payload       JSON          NOT NULL DEFAULT (JSON_OBJECT()),
  reason        VARCHAR(1000) NOT NULL,
  requested_by  BINARY(16)    NOT NULL,
  requested_at  DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  approver_rule JSON,                  -- who may decide, e.g. {"role":"system_admin"} or {"matter_lead":true}
  status        VARCHAR(64)   NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending', 'approved', 'declined', 'cancelled', 'expired')),
  decided_by    BINARY(16),
  decided_at    DATETIME(6),
  decision_note TEXT,
  expires_at    DATETIME(6),
  CONSTRAINT ck_wf_no_self_approval CHECK (decided_by IS NULL OR decided_by <> requested_by),
  CONSTRAINT ck_wf_decline_reason   CHECK (status <> 'declined' OR decision_note IS NOT NULL)
);
CREATE INDEX ix_wf_approval_pending ON wf_approval_request (request_type, requested_at);
CREATE INDEX ix_wf_approval_subject ON wf_approval_request (subject_type, subject_id);

-- Four-eyes in the database, not only in the API: a request starts pending and
-- is made by the signed-in user; it is decided once, by a different signed-in
-- user, and is frozen after that. (@app_user_id is set per request by the
-- service; the API remains responsible for authenticating that user.)
DELIMITER $$
CREATE TRIGGER wf_approval_request_guard_ins BEFORE INSERT ON wf_approval_request FOR EACH ROW
BEGIN
  IF NEW.status <> 'pending' OR NEW.decided_by IS NOT NULL OR NEW.decided_at IS NOT NULL THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'An approval request starts pending; a second person decides it';
  END IF;
  IF @app_user_id IS NOT NULL AND NOT (NEW.requested_by <=> @app_user_id) THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'requested_by must be the signed-in user';
  END IF;
END$$
CREATE TRIGGER wf_approval_request_guard_upd BEFORE UPDATE ON wf_approval_request FOR EACH ROW
BEGIN
  IF OLD.status <> 'pending' THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'A decided approval request cannot change';
  END IF;
  IF NOT (NEW.request_type <=> OLD.request_type AND NEW.subject_type <=> OLD.subject_type
          AND NEW.subject_id <=> OLD.subject_id AND NEW.payload <=> OLD.payload AND NEW.reason <=> OLD.reason
          AND NEW.requested_by <=> OLD.requested_by AND NEW.requested_at <=> OLD.requested_at) THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'Only the decision of an approval request can change';
  END IF;
  IF NEW.status IN ('approved', 'declined') THEN
    IF @app_user_id IS NULL OR NOT (NEW.decided_by <=> @app_user_id) THEN
      SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'decided_by must be the signed-in user';
    END IF;
    SET NEW.decided_at = COALESCE(NEW.decided_at, NOW(6));
  END IF;
END$$
DELIMITER ;
