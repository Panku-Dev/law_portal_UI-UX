-- =============================================================================
-- Per-firm database roles and grants (DATABASE_DESIGN §7.1)
-- -----------------------------------------------------------------------------
-- Usage (as a database admin, after every migration of that firm's schema):
--   psql -d legalops_cell -v firm=firm_acme -f db/roles/firm_roles.sql
--   psql ... -v firm=firm_acme -v logins='app=legalops_api,portal=legalops_portal_api' -f ...
--
-- Idempotent: creates missing roles, puts every object under the owner role,
-- revokes everything, then grants from scratch inside one transaction. Run it
-- again after every migration; it is the only place grants are defined.
--
-- Roles (all NOLOGIN; services log in as their own user and SET LOCAL ROLE):
--   <firm>_owner      owns the schema and every object. Nobody logs in as it.
--   <firm>_migrator   may SET ROLE <firm>_owner to run migrations and the
--                     monthly sys_ensure_month_partitions() job.
--   <firm>_app        firm workspace API. Read/insert/update; no DELETE except
--                     on link tables; insert-only on append-only tables; never
--                     sees credentials, MFA secrets or session token hashes.
--   <firm>_portal     client portal API. ONLY the ptl_v_* views and the public
--                     ptl_* functions (15_portal_api.sql). No table access.
--   <firm>_report     read replica: reporting / exports. No secrets.
--   <firm>_retention  approved retention runs: delete / anonymise, drop
--                     expired partitions through sys_drop_expired_partition().
--   <firm>_auth       sign-in service: credentials, MFA, sessions, login events.
--
-- Why DELETE is withheld at grant level: sys_forbid_delete() trusts the GUC
-- app.retention_run, and any role can SET a custom GUC. Only the retention
-- role holds DELETE on business tables, so for every other role the trigger
-- is a second wall, not the only one.
--
-- Login users are granted these roles WITH INHERIT FALSE, SET TRUE (PG16+):
-- a connection that forgets SET LOCAL ROLE has no privileges at all.
-- Each transaction from a service then runs:
--   SET LOCAL ROLE firm_acme_app;
--   SET LOCAL search_path = firm_acme, public, pg_temp;
--   SET LOCAL app.user_id = '...';  (portal: also app.client_id, app.session_id)
-- =============================================================================

\set ON_ERROR_STOP on
\if :{?firm}
\else
  \echo 'Usage: psql -v firm=firm_<code> -f db/roles/firm_roles.sql'
  \quit
\endif

SELECT (:'firm' ~ '^firm_[a-z][a-z0-9_]{1,40}$'
        AND EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = :'firm')) AS firm_ok \gset
\if :firm_ok
\else
  \echo 'firm must name an existing schema like firm_acme'
  \quit
\endif

\set owner     :firm _owner
\set migrator  :firm _migrator
\set app       :firm _app
\set portal    :firm _portal
\set report    :firm _report
\set retention :firm _retention
\set auth      :firm _auth
\if :{?logins}
\else
  \set logins ''
\endif

BEGIN;

-- ---------------------------------------------------------------------------
-- 1. Roles and memberships
-- ---------------------------------------------------------------------------
SELECT format('CREATE ROLE %I NOLOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS', r)
FROM unnest(ARRAY[:'owner', :'migrator', :'app', :'portal', :'report', :'retention', :'auth']) AS r
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r)
\gexec

-- Every firm role stays NOLOGIN, whatever happened to it since.
SELECT format('ALTER ROLE %I NOLOGIN NOSUPERUSER NOBYPASSRLS', r)
FROM unnest(ARRAY[:'owner', :'migrator', :'app', :'portal', :'report', :'retention', :'auth']) AS r
\gexec

GRANT :"owner" TO :"migrator" WITH INHERIT FALSE, SET TRUE;

-- Service logins named on the command line (logins='app=legalops_api,...').
SELECT format('GRANT %I TO %I WITH INHERIT FALSE, SET TRUE', :'firm' || '_' || k, l)
FROM (SELECT btrim(split_part(x, '=', 1)) AS k, btrim(split_part(x, '=', 2)) AS l
      FROM unnest(string_to_array(:'logins', ',')) AS x) AS p
WHERE k IN ('migrator', 'app', 'portal', 'report', 'retention', 'auth')
  AND EXISTS (SELECT 1 FROM pg_roles WHERE rolname = l AND rolcanlogin)
\gexec

-- ---------------------------------------------------------------------------
-- 2. Ownership: schema and every object belong to the owner role. This also
-- moves SECURITY DEFINER functions off whoever created them (never a superuser).
-- ---------------------------------------------------------------------------
ALTER SCHEMA :"firm" OWNER TO :"owner";

SELECT format('ALTER %s %I.%I OWNER TO %I',
              CASE c.relkind WHEN 'v' THEN 'VIEW' WHEN 'm' THEN 'MATERIALIZED VIEW'
                             WHEN 'S' THEN 'SEQUENCE' WHEN 'f' THEN 'FOREIGN TABLE' ELSE 'TABLE' END,
              n.nspname, c.relname, :'owner')
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = :'firm'
  AND c.relkind IN ('r', 'p', 'v', 'm', 'S', 'f')
  AND c.relowner <> :'owner'::regrole
\gexec

SELECT format('ALTER %s %s OWNER TO %I',
              CASE p.prokind WHEN 'p' THEN 'PROCEDURE' ELSE 'FUNCTION' END, p.oid::regprocedure, :'owner')
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = :'firm' AND p.prokind IN ('f', 'p') AND p.proowner <> :'owner'::regrole
\gexec

SELECT format('ALTER TYPE %I.%I OWNER TO %I', n.nspname, t.typname, :'owner')
FROM pg_type t
JOIN pg_namespace n ON n.oid = t.typnamespace
LEFT JOIN pg_class c ON c.oid = t.typrelid
WHERE n.nspname = :'firm'
  AND t.typowner <> :'owner'::regrole
  AND (t.typtype IN ('e', 'd', 'r') OR (t.typtype = 'c' AND c.relkind = 'c'))
\gexec

-- Objects the owner creates later: functions are not executable by PUBLIC.
-- (Global form on purpose: IN SCHEMA cannot revoke a global default.)
ALTER DEFAULT PRIVILEGES FOR ROLE :"owner" REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- ---------------------------------------------------------------------------
-- 3. Clean slate
-- ---------------------------------------------------------------------------
REVOKE ALL ON SCHEMA :"firm" FROM PUBLIC;
SELECT format('REVOKE ALL ON ALL %s IN SCHEMA %I FROM PUBLIC, %I, %I, %I, %I, %I, %I',
              k, :'firm', :'migrator', :'app', :'portal', :'report', :'retention', :'auth')
FROM unnest(ARRAY['TABLES', 'SEQUENCES', 'FUNCTIONS']) AS k
\gexec
-- Column privileges survive a table-level REVOKE ALL; clear them too.
SELECT format('REVOKE ALL (%I) ON %I.%I FROM %I', a.attname, :'firm', c.relname, r.rolname)
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace AND n.nspname = :'firm'
JOIN pg_attribute a ON a.attrelid = c.oid AND a.attacl IS NOT NULL
CROSS JOIN LATERAL aclexplode(a.attacl) AS x
JOIN pg_roles r ON r.oid = x.grantee
WHERE r.rolname <> :'owner'
GROUP BY c.relname, a.attname, r.rolname
\gexec

GRANT USAGE ON SCHEMA :"firm" TO :"app", :"portal", :"report", :"retention", :"auth";

-- Working set used below: base tables (not partitions), append-only tables
-- (they carry trg_append_only), and views.
CREATE TEMP TABLE _obj ON COMMIT DROP AS
SELECT c.relname AS name,
       c.relkind IN ('v', 'm') AS is_view,
       EXISTS (SELECT 1 FROM pg_trigger t WHERE t.tgrelid = c.oid AND t.tgname = 'trg_append_only') AS append_only
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = :'firm'
  AND c.relkind IN ('r', 'p', 'v', 'm')
  AND NOT c.relispartition;

-- Secrets: only the auth service reads them.
CREATE TEMP TABLE _secret (name text PRIMARY KEY) ON COMMIT DROP;
INSERT INTO _secret VALUES ('iam_credential'), ('iam_mfa_factor'), ('iam_backup_code'), ('iam_session');

-- ---------------------------------------------------------------------------
-- 4. Firm workspace API
-- ---------------------------------------------------------------------------
SELECT format('GRANT %s ON %I.%I TO %I',
              CASE WHEN o.is_view OR o.name IN ('iam_login_event', 'aud_partition_seal') THEN 'SELECT'
                   WHEN o.append_only THEN 'SELECT, INSERT'
                   ELSE 'SELECT, INSERT, UPDATE' END,
              :'firm', o.name, :'app')
FROM _obj o
WHERE o.name NOT IN (SELECT name FROM _secret)
  AND o.name NOT LIKE 'ptl\_v\_%'
\gexec

-- Deleting a link row is how a link is undone; none of these carry history.
SELECT format('GRANT DELETE ON %I.%I TO %I', :'firm', t, :'app')
FROM unnest(ARRAY['cfg_practice_area_matter_type', 'tsk_dependency', 'cal_event_participant',
                  'crm_interaction_participant', 'ptl_action_recipient', 'user_preference',
                  'ntf_preference', 'kn_item_document', 'cap_profile_practice_area',
                  'sys_idempotency', 'saved_view']) AS t
WHERE to_regclass(format('%I.%I', :'firm', t)) IS NOT NULL
\gexec

-- Sessions: the workspace lists them and signs people out, never sees hashes.
SELECT format('GRANT SELECT (%s) ON %I.iam_session TO %I',
              string_agg(quote_ident(a.attname), ', ' ORDER BY a.attnum), :'firm', :'app')
FROM pg_attribute a
WHERE a.attrelid = format('%I.iam_session', :'firm')::regclass
  AND a.attnum > 0 AND NOT a.attisdropped AND a.attname <> 'token_hash'
\gexec
SELECT format('GRANT UPDATE (revoked_at, revoke_reason) ON %I.iam_session TO %I', :'firm', :'app')
\gexec

GRANT USAGE ON ALL SEQUENCES IN SCHEMA :"firm" TO :"app";

-- Plain functions only: not the portal API, not DDL helpers, not maintenance.
-- (Trigger functions need no EXECUTE to fire.)
SELECT format('GRANT EXECUTE ON FUNCTION %s TO %I', p.oid::regprocedure, :'app')
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = :'firm'
  AND p.prokind = 'f'
  AND p.prorettype <> 'trigger'::regtype
  AND p.proname NOT LIKE 'ptl\_%'
  AND p.proname NOT IN ('sys_drop_expired_partition', 'sys_ensure_month_partitions',
                        'sys_attach_std_triggers', 'sys_make_append_only')
\gexec

-- ---------------------------------------------------------------------------
-- 5. Client portal API: views and the published functions, nothing else
-- ---------------------------------------------------------------------------
SELECT format('GRANT SELECT ON %I.%I TO %I', :'firm', o.name, :'portal')
FROM _obj o WHERE o.is_view AND o.name LIKE 'ptl\_v\_%'
\gexec

-- ptl_session_* are called inside the views, so the caller needs EXECUTE.
-- ptl_deny / ptl_require_* / ptl_log / ptl_setting_bool stay internal.
SELECT format('GRANT EXECUTE ON FUNCTION %s TO %I', p.oid::regprocedure, :'portal')
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = :'firm'
  AND p.proname LIKE 'ptl\_%'
  AND p.proname NOT IN ('ptl_deny', 'ptl_require_context', 'ptl_require_admin', 'ptl_log', 'ptl_setting_bool')
\gexec

-- ---------------------------------------------------------------------------
-- 6. Reporting (read replica). The reporting API still filters rows with
-- acl_visible_matter_ids() for the person asking; this role is not a bypass.
-- ---------------------------------------------------------------------------
SELECT format('GRANT SELECT ON %I.%I TO %I', :'firm', o.name, :'report')
FROM _obj o
WHERE o.name NOT IN (SELECT name FROM _secret)
  AND o.name NOT IN ('iam_invite', 'sys_integration')
  AND o.name NOT LIKE 'ptl\_v\_%'
\gexec
SELECT format('GRANT EXECUTE ON FUNCTION %I.acl_visible_matter_ids(uuid) TO %I', :'firm', :'report')
\gexec

-- ---------------------------------------------------------------------------
-- 7. Retention (only inside an approved retention_run)
-- ---------------------------------------------------------------------------
SELECT format('GRANT %s ON %I.%I TO %I',
              CASE WHEN o.is_view THEN 'SELECT'
                   WHEN o.append_only THEN 'SELECT'
                   ELSE 'SELECT, UPDATE, DELETE' END,
              :'firm', o.name, :'retention')
FROM _obj o
WHERE o.name NOT IN (SELECT name FROM _secret)
  AND o.name NOT LIKE 'ptl\_v\_%'
\gexec
SELECT format('GRANT INSERT ON %I.%I TO %I', :'firm', t, :'retention')
FROM unnest(ARRAY['aud_event', 'sys_outbox', 'aud_partition_seal']) AS t
\gexec
SELECT format('GRANT EXECUTE ON FUNCTION %I.sys_drop_expired_partition(regclass, uuid) TO %I', :'firm', :'retention')
\gexec

-- ---------------------------------------------------------------------------
-- 8. Sign-in service
-- ---------------------------------------------------------------------------
SELECT format('GRANT %s ON %I.%I TO %I', g, :'firm', t, :'auth')
FROM (VALUES
  ('iam_user',        'SELECT, UPDATE'),                     -- status, last_login_at, lockout
  ('iam_credential',  'SELECT, INSERT, UPDATE'),
  ('iam_mfa_factor',  'SELECT, INSERT, UPDATE, DELETE'),
  ('iam_backup_code', 'SELECT, INSERT, UPDATE, DELETE'),     -- regenerate replaces the set
  ('iam_session',     'SELECT, INSERT, UPDATE, DELETE'),     -- expired-session cleanup
  ('iam_login_event', 'SELECT, INSERT'),
  ('iam_invite',      'SELECT, UPDATE'),                     -- accept
  ('ptl_membership',  'SELECT'),                             -- organisations at portal sign-in
  ('firm_profile',    'SELECT'),                             -- branding on the sign-in page
  ('cfg_setting',     'SELECT'),                             -- security.* settings
  ('aud_event',       'SELECT, INSERT'),
  ('sys_outbox',      'INSERT')
) AS x (t, g)
\gexec

COMMIT;

\echo Roles and grants applied for :firm
