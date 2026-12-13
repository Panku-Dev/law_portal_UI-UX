-- =============================================================================
-- FIRM DATABASE · upgrade 02 · Permission catalogue and per-person permissions
-- For a firm database created before iam_permission existed. Run as the firm's owner account:
--   1. this file          (tables, view; the foreign key waits for step 3)
--   2. 20_seed_starter_pack.sql   (fills the catalogue and the role defaults; safe to re-run)
--   3. this file again    (adds the foreign key now that the catalogue is full)
-- Idempotent: each step checks before it changes anything. New firms need none of this.
-- =============================================================================
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS iam_permission (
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

CREATE TABLE IF NOT EXISTS iam_user_permission (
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

-- Unique index and no-delete trigger exist only on first run.
SET @i = (SELECT COUNT(*) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = 'iam_user_permission' AND INDEX_NAME = 'ux_iam_user_permission_active');
SET @q = IF(@i = 0, 'CREATE UNIQUE INDEX ux_iam_user_permission_active ON iam_user_permission (user_id, permission_code, active_key)', 'DO 0');
PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;

DROP TRIGGER IF EXISTS iam_user_permission_no_delete;
CREATE TRIGGER iam_user_permission_no_delete BEFORE DELETE ON iam_user_permission FOR EACH ROW CALL sys_forbid_delete('iam_user_permission');

CREATE OR REPLACE VIEW acl_v_matter_read_grant AS
  SELECT lr.user_id, rp.scope AS perm_scope, lr.scope_type, lr.scope_id
  FROM acl_v_user_live_role lr
  JOIN iam_role_permission rp ON rp.role_id = lr.role_id
  WHERE rp.permission_code = 'matter.read' AND rp.scope <> 'none'
    AND NOT EXISTS (SELECT 1 FROM iam_user_permission up                 -- a person-level revoke wins
                    WHERE up.user_id = lr.user_id AND up.permission_code = 'matter.read'
                      AND up.effect = 'revoke' AND up.revoked_at IS NULL)
  UNION ALL
  SELECT up.user_id, up.scope, 'firm', NULL                                -- a person-level grant (iam_user_permission)
  FROM iam_user_permission up
  WHERE up.permission_code = 'matter.read' AND up.effect = 'grant'
    AND up.revoked_at IS NULL AND up.scope <> 'none';

-- Step 3: the foreign key, once every code in use is in the catalogue.
SET @f = (SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS WHERE CONSTRAINT_SCHEMA = DATABASE()
          AND TABLE_NAME = 'iam_role_permission' AND CONSTRAINT_TYPE = 'FOREIGN KEY'
          AND CONSTRAINT_NAME = 'fk_iam_role_permission_code');
SET @n = (SELECT COUNT(*) FROM iam_permission);
SET @q = IF(@f = 0 AND @n > 0, 'ALTER TABLE iam_role_permission ADD CONSTRAINT fk_iam_role_permission_code FOREIGN KEY (permission_code) REFERENCES iam_permission (code)', 'DO 0');
PREPARE s FROM @q; EXECUTE s; DEALLOCATE PREPARE s;
