-- =============================================================================
-- Control-plane roles and grants (miaki_control). MySQL 8.4.
-- -----------------------------------------------------------------------------
-- Run through db/roles/apply.sh control-grants [logins] after every control-
-- plane schema change. Idempotent: creates missing roles, revokes everything
-- from them, then grants from scratch based on information_schema.
-- Like firm_grants.sql this file only PRINTS statements; apply.sh pipes them
-- into a second mysql client.
--
-- Roles:
--   miaki_router       Read-only host routing lookup: SELECT on firm,
--                      tenant_placement and firm_setup_flag only.
--   miaki_console_app  Miaki console API: SELECT, INSERT, UPDATE on every
--                      miaki_control table; SELECT, INSERT only (no UPDATE) on
--                      append-only tables (audit_event, firm_status_history);
--                      no DELETE anywhere; no DDL.
--
-- Each service login holds exactly ONE role with SET DEFAULT ROLE NONE.
-- =============================================================================

WITH
  obj AS (
    SELECT t.TABLE_NAME AS name,
           t.TABLE_TYPE = 'VIEW' AS is_view,
           EXISTS (SELECT 1 FROM information_schema.TRIGGERS g
                   WHERE g.TRIGGER_SCHEMA = t.TABLE_SCHEMA AND g.EVENT_OBJECT_TABLE = t.TABLE_NAME
                     AND g.ACTION_STATEMENT LIKE '%ctl\_append\_only%') AS append_only
    FROM information_schema.TABLES t
    WHERE t.TABLE_SCHEMA = 'miaki_control'
  ),
  router_tbl AS (
    SELECT 'firm' AS name
    UNION ALL SELECT 'tenant_placement'
    UNION ALL SELECT 'firm_setup_flag'
  ),
  stmts AS (
    -- 1. Roles exist, and hold nothing
    SELECT 10 AS ord, '' AS k,
           'CREATE ROLE IF NOT EXISTS ''miaki_router'', ''miaki_console_app'';' AS stmt
    UNION ALL
    SELECT 11, '',
           'REVOKE ALL PRIVILEGES, GRANT OPTION FROM ''miaki_router'', ''miaki_console_app'';'

    -- 2. Router role: SELECT on firm, tenant_placement, firm_setup_flag only
    UNION ALL
    SELECT 20, o.name, CONCAT('GRANT SELECT ON `miaki_control`.`', o.name, '` TO ''miaki_router'';')
    FROM obj o JOIN router_tbl r ON r.name = o.name

    -- 3. Console API role: SELECT/INSERT/UPDATE; SELECT/INSERT only on append-only tables; no DELETE
    UNION ALL
    SELECT 30, o.name, CONCAT('GRANT ',
             CASE WHEN o.is_view THEN 'SELECT'
                  WHEN o.append_only THEN 'SELECT, INSERT'
                  ELSE 'SELECT, INSERT, UPDATE' END,
             ' ON `miaki_control`.`', o.name, '` TO ''miaki_console_app'';')
    FROM obj o
  )
SELECT stmt
FROM stmts
WHERE EXISTS (SELECT 1 FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = 'miaki_control')
ORDER BY ord, k;
