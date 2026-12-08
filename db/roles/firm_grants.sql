-- =============================================================================
-- Per-firm roles and grants (DATABASE_DESIGN §7.1). MySQL 8.4.
-- -----------------------------------------------------------------------------
-- Run through db/roles/apply.sh grants <code> [logins] after EVERY migration of
-- that firm's database; it is the only place grants are defined. Idempotent:
-- creates missing roles, revokes everything from them, then grants from
-- scratch from what information_schema shows now.
-- Like firm_bootstrap.sql this file only PRINTS statements; apply.sh pipes them
-- into a second mysql client. Each GRANT is atomic, but the set is not: for a
-- moment after the REVOKE the roles hold nothing, so run it in the migration
-- window (requests in that moment fail closed, never open).
-- Input: @firm = 'firm_<code>' (an existing firm database).
--
-- Roles (MySQL roles are server-wide, hence the firm prefix):
--   firm_<code>_app        firm workspace API. SELECT/INSERT/UPDATE; DELETE only
--                          on link tables; INSERT-only on append-only tables;
--                          never sees credentials, MFA secrets or token hashes.
--   firm_<code>_portal     client portal API. ONLY the ptl_v_* views and the
--                          public ptl_* procedures (15_portal_api.sql).
--   firm_<code>_report     read replica: reporting / exports. No secrets.
--   firm_<code>_retention  approved retention runs: anonymise / delete, and
--                          drop expired partitions via sys_drop_expired_partition.
--                          Read-only on holds, approvals, policies and configuration.
--   firm_<code>_auth       sign-in service: credentials, MFA, sessions.
--
-- Why DELETE is withheld at grant level: sys_forbid_delete trusts the session
-- variable @app_retention_run, and any session can set it. Only the retention
-- role holds DELETE on business tables, so for every other role the trigger is
-- a second wall, not the only one.
--
-- Each service login holds exactly ONE of these roles (apply.sh refuses a
-- second one), so SET ROLE ALL cannot reach another firm or another role.
-- Service logins get these roles with NO default role (apply.sh does
-- SET DEFAULT ROLE NONE; the server runs activate_all_roles_on_login = OFF):
-- a connection that forgets SET ROLE has no privileges at all. Each request:
--   SET ROLE 'firm_acme_app';  USE firm_acme;
--   SET @app_user_id = UUID_TO_BIN(?, 1), @app_request_id = ?;
--   (portal: also @app_client_id, @app_session_id)
-- and the pool runs RESET CONNECTION (mysql_reset_connection) before reuse.
--
-- Views, routines and triggers run as their DEFINER (firm_<code>_owner), so a
-- role needs SELECT on a view or EXECUTE on a routine, never on what is behind.
-- =============================================================================

WITH
  r AS (
    SELECT CONCAT(@firm, '_app')       AS app,
           CONCAT(@firm, '_portal')    AS portal,
           CONCAT(@firm, '_report')    AS report,
           CONCAT(@firm, '_retention') AS retention,
           CONCAT(@firm, '_auth')      AS auth
  ),
  -- Base tables and views of this firm. append_only = guarded by sys_append_only.
  obj AS (
    SELECT t.TABLE_NAME AS name,
           t.TABLE_TYPE = 'VIEW' AS is_view,
           EXISTS (SELECT 1 FROM information_schema.TRIGGERS g
                   WHERE g.TRIGGER_SCHEMA = t.TABLE_SCHEMA AND g.EVENT_OBJECT_TABLE = t.TABLE_NAME
                     AND g.ACTION_STATEMENT LIKE '%sys\_append\_only%') AS append_only
    FROM information_schema.TABLES t
    WHERE t.TABLE_SCHEMA = @firm
  ),
  -- Secrets: only the sign-in service reads them.
  secret AS (
    SELECT 'iam_credential' AS name UNION ALL SELECT 'iam_mfa_factor'
    UNION ALL SELECT 'iam_backup_code' UNION ALL SELECT 'iam_session'
  ),
  -- Deleting a link row is how a link is undone; none of these carry history.
  link AS (
    SELECT 'cfg_practice_area_matter_type' AS name UNION ALL SELECT 'tsk_dependency'
    UNION ALL SELECT 'cal_event_participant'   UNION ALL SELECT 'crm_interaction_participant'
    UNION ALL SELECT 'ptl_action_recipient'    UNION ALL SELECT 'user_preference'
    UNION ALL SELECT 'ntf_preference'          UNION ALL SELECT 'kn_item_document'
    UNION ALL SELECT 'cap_profile_practice_area' UNION ALL SELECT 'sys_idempotency'
    UNION ALL SELECT 'saved_view'
  ),
  -- Governance: who may see / keep / delete what. The retention role reads these
  -- but never changes them, so it cannot release a hold, approve its own run or
  -- shorten a policy (retention_run alone: it records progress; its trigger
  -- refuses approval without a second person).
  governed AS (
    SELECT name FROM obj
    WHERE name IN ('legal_hold', 'wf_approval_request', 'cfg_retention_policy', 'firm_profile',
                   'iam_role', 'iam_role_permission', 'iam_user_role', 'acl_grant', 'sys_integration', 'kpi_definition')
       OR name LIKE 'cfg\_%' OR name LIKE 'tpl\_%'
  ),
  auth_tbl AS (
    SELECT 'iam_user' AS name, 'SELECT, UPDATE' AS privs                 -- status, last_login_at, lockout
    UNION ALL SELECT 'iam_credential',  'SELECT, INSERT, UPDATE'
    UNION ALL SELECT 'iam_mfa_factor',  'SELECT, INSERT, UPDATE, DELETE'
    UNION ALL SELECT 'iam_backup_code', 'SELECT, INSERT, UPDATE, DELETE'  -- regenerate replaces the set
    UNION ALL SELECT 'iam_session',     'SELECT, INSERT, UPDATE, DELETE'  -- expired-session cleanup
    UNION ALL SELECT 'iam_login_event', 'SELECT, INSERT'
    UNION ALL SELECT 'iam_invite',      'SELECT, UPDATE'                  -- accept
    UNION ALL SELECT 'ptl_membership',  'SELECT'                          -- organisations at portal sign-in
    UNION ALL SELECT 'firm_profile',    'SELECT'                          -- branding on the sign-in page
    UNION ALL SELECT 'cfg_setting',     'SELECT'                          -- security.* settings
    UNION ALL SELECT 'aud_event',       'SELECT, INSERT'
    UNION ALL SELECT 'sys_outbox',      'INSERT'
  ),
  rtn AS (
    SELECT ROUTINE_NAME AS name, ROUTINE_TYPE AS kind
    FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = @firm
  ),
  stmts AS (
    -- 1. Roles exist, and hold nothing
    SELECT 10 AS ord, '' AS k, CONCAT('CREATE ROLE IF NOT EXISTS ''', r.app, ''', ''', r.portal, ''', ''',
                                      r.report, ''', ''', r.retention, ''', ''', r.auth, ''';') AS stmt
    FROM r
    UNION ALL
    SELECT 11, '', CONCAT('REVOKE ALL PRIVILEGES, GRANT OPTION FROM ''', r.app, ''', ''', r.portal, ''', ''',
                          r.report, ''', ''', r.retention, ''', ''', r.auth, ''';')
    FROM r

    -- 2. Firm workspace API
    UNION ALL
    SELECT 20, o.name, CONCAT('GRANT ',
             CASE WHEN o.is_view OR o.name IN ('iam_login_event', 'aud_partition_seal') THEN 'SELECT'
                  WHEN o.append_only THEN 'SELECT, INSERT'
                  WHEN o.name IN (SELECT name FROM link) THEN 'SELECT, INSERT, UPDATE, DELETE'
                  ELSE 'SELECT, INSERT, UPDATE' END,
             ' ON `', @firm, '`.`', o.name, '` TO ''', r.app, ''';')
    FROM obj o, r
    WHERE o.name NOT IN (SELECT name FROM secret) AND o.name NOT LIKE 'ptl\_v\_%'
    UNION ALL
    -- Sessions: the workspace lists them and signs people out, never sees hashes.
    SELECT 21, '', CONCAT('GRANT SELECT (',
             GROUP_CONCAT(CONCAT('`', c.COLUMN_NAME, '`') ORDER BY c.ORDINAL_POSITION SEPARATOR ', '),
             '), UPDATE (`revoked_at`, `revoke_reason`) ON `', @firm, '`.`iam_session` TO ''', MAX(r.app), ''';')
    FROM information_schema.COLUMNS c, r
    WHERE c.TABLE_SCHEMA = @firm AND c.TABLE_NAME = 'iam_session' AND c.COLUMN_NAME <> 'token_hash'
    UNION ALL
    -- Plain functions only: not the portal API, not maintenance or internals.
    SELECT 22, x.name, CONCAT('GRANT EXECUTE ON FUNCTION `', @firm, '`.`', x.name, '` TO ''', r.app, ''';')
    FROM rtn x, r
    WHERE x.kind = 'FUNCTION' AND x.name NOT LIKE 'ptl\_%' AND x.name NOT LIKE 'sys\_i\_%'

    -- 3. Client portal API: the views and the published procedures, nothing else
    UNION ALL
    SELECT 30, o.name, CONCAT('GRANT SELECT ON `', @firm, '`.`', o.name, '` TO ''', r.portal, ''';')
    FROM obj o, r
    WHERE o.is_view AND o.name LIKE 'ptl\_v\_%'
    UNION ALL
    SELECT 31, x.name, CONCAT('GRANT EXECUTE ON PROCEDURE `', @firm, '`.`', x.name, '` TO ''', r.portal, ''';')
    FROM rtn x, r
    WHERE x.kind = 'PROCEDURE' AND x.name LIKE 'ptl\_%' AND x.name NOT LIKE 'ptl\_i\_%'

    -- 4. Reporting (read replica). The reporting API still filters rows through
    --    acl_v_visible_matter for the person asking; this role is not a bypass.
    UNION ALL
    SELECT 40, o.name, CONCAT('GRANT SELECT ON `', @firm, '`.`', o.name, '` TO ''', r.report, ''';')
    FROM obj o, r
    WHERE o.name NOT IN (SELECT name FROM secret)
      AND o.name NOT IN ('iam_invite', 'sys_integration')
      AND o.name NOT LIKE 'ptl\_v\_%'
    UNION ALL
    SELECT 41, '', CONCAT('GRANT EXECUTE ON FUNCTION `', @firm, '`.`acl_can_see_matter` TO ''', r.report, ''';')
    FROM r

    -- 5. Retention (only inside an approved retention_run; sets @app_retention_run)
    UNION ALL
    SELECT 50, o.name, CONCAT('GRANT ',
             CASE WHEN o.is_view OR o.append_only OR o.name IN (SELECT name FROM governed) THEN 'SELECT'
                  WHEN o.name IN ('aud_partition_seal', 'retention_run') THEN 'SELECT, INSERT, UPDATE'
                  ELSE 'SELECT, UPDATE, DELETE' END,
             ' ON `', @firm, '`.`', o.name, '` TO ''', r.retention, ''';')
    FROM obj o, r
    WHERE o.name NOT IN (SELECT name FROM secret) AND o.name NOT LIKE 'ptl\_v\_%'
    UNION ALL
    SELECT 51, t.name, CONCAT('GRANT INSERT ON `', @firm, '`.`', t.name, '` TO ''', r.retention, ''';')
    FROM (SELECT 'aud_event' AS name UNION ALL SELECT 'sys_outbox') t, r
    UNION ALL
    SELECT 52, x.name, CONCAT('GRANT EXECUTE ON PROCEDURE `', @firm, '`.`', x.name, '` TO ''', r.retention, ''';')
    FROM rtn x, r
    WHERE x.kind = 'PROCEDURE' AND x.name IN ('sys_drop_expired_partition', 'sys_list_expired_partitions')

    -- 6. Sign-in service
    UNION ALL
    SELECT 60, a.name, CONCAT('GRANT ', a.privs, ' ON `', @firm, '`.`', a.name, '` TO ''', r.auth, ''';')
    FROM auth_tbl a JOIN obj o ON o.name = a.name, r
  )
SELECT stmt
FROM stmts
WHERE @firm REGEXP '^firm_[a-z][a-z0-9_]{1,30}$'
  AND EXISTS (SELECT 1 FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = @firm)
ORDER BY ord, k;
