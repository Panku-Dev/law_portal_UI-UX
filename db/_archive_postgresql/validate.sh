#!/usr/bin/env bash
# Apply every DDL file to a throwaway PostgreSQL 18 container and report errors.
# Usage: bash db/validate.sh            (needs Docker running)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
NAME="legalops-ddl-check"
IMAGE="postgres:18"

docker rm -f "$NAME" >/dev/null 2>&1 || true
docker run -d --name "$NAME" -e POSTGRES_PASSWORD=check -v "$HERE:/db:ro" "$IMAGE" >/dev/null
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true' EXIT

until docker exec "$NAME" pg_isready -U postgres >/dev/null 2>&1; do sleep 1; done
sleep 2

psql() { docker exec -i "$NAME" psql -U postgres -v ON_ERROR_STOP=1 -q "$@"; }

echo "== control plane"
psql -c "CREATE DATABASE miaki_control;"
psql -d miaki_control -f /db/control/00_control_plane.sql

echo "== firm schema (two tenants, to prove schema-per-firm isolation)"
psql -c "CREATE DATABASE legalops_cell;"
psql -d legalops_cell -c "CREATE EXTENSION IF NOT EXISTS pg_trgm;"
for tenant in firm_acme firm_demo; do
  echo "-- $tenant"
  {
    echo "CREATE SCHEMA $tenant;"
    echo "SET search_path TO $tenant, public;"
    for f in "$HERE"/firm/[0-9]*.sql; do
      echo "\\echo $(basename "$f")"
      echo "\\i /db/firm/$(basename "$f")"
    done
    echo "SELECT sys_ensure_month_partitions('aud_event', current_date, 3);"
    echo "SELECT sys_next_ref('MTR', '2026');"
  } | psql -d legalops_cell
done

echo "== smoke checks"
psql -d legalops_cell <<'SQL'
SET search_path TO firm_acme, public;
-- hard delete is blocked
DO $$ BEGIN
  INSERT INTO cfg_practice_area (code, name) VALUES ('corp', 'Corporate');
  BEGIN
    DELETE FROM cfg_practice_area WHERE code = 'corp';
    RAISE EXCEPTION 'delete was not blocked';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;
-- audit is append-only
INSERT INTO aud_event (category, action, actor_type, entity_type, summary)
VALUES ('business', 'test.created', 'system', 'test', 'smoke test');
DO $$ BEGIN
  BEGIN
    UPDATE aud_event SET summary = 'changed';
    RAISE EXCEPTION 'update was not blocked';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;
SELECT count(*) AS cfg_changes_logged FROM cfg_change_log;
SELECT count(*) AS matter_transitions FROM cfg_status_transition WHERE workflow_code = 'matter';
SQL

echo "== portal sample data (sample only, firm_acme)"
psql -d legalops_cell <<'SQL'
SET search_path TO firm_acme, public;
INSERT INTO cfg_practice_area (id, code, name) VALUES ('00000000-0000-7000-8000-0000000000a1', 'lit', 'Litigation');
INSERT INTO cfg_matter_type (id, code, name) VALUES ('00000000-0000-7000-8000-0000000000a2', 'civil_suit', 'Civil suit');
INSERT INTO iam_user (id, user_type, status, full_name, email) VALUES
  ('00000000-0000-7000-8000-000000000001', 'staff',  'active', 'Sample Lawyer',       'lawyer@example.test'),
  ('00000000-0000-7000-8000-000000000002', 'client', 'active', 'Sample Client Admin', 'admin@client.example.test');
INSERT INTO crm_client (id, client_no, legal_name, display_name, relationship_partner_id)
VALUES ('00000000-0000-7000-8000-000000000010', 'CL-0001', 'Sample Client Ltd', 'Sample Client',
        '00000000-0000-7000-8000-000000000001');
INSERT INTO ptl_membership (id, user_id, client_id, portal_role, matter_scope, status, approved_by, approved_at)
VALUES ('00000000-0000-7000-8000-000000000020', '00000000-0000-7000-8000-000000000002',
        '00000000-0000-7000-8000-000000000010', 'client_admin', 'all', 'active',
        '00000000-0000-7000-8000-000000000001', now());
INSERT INTO iam_session (id, user_id, token_hash, portal, idle_expires_at, absolute_expires_at)
VALUES ('00000000-0000-7000-8000-000000000030', '00000000-0000-7000-8000-000000000002', 'smoke-token-hash',
        'client_portal', now() + interval '30 minutes', now() + interval '12 hours');
INSERT INTO mat_matter (id, matter_no, client_id, title, matter_type_id, practice_area_id, stage, priority, lead_user_id)
VALUES ('00000000-0000-7000-8000-000000000040', 'MTR-2026-0001', '00000000-0000-7000-8000-000000000010',
        'Sample suit', '00000000-0000-7000-8000-0000000000a2', '00000000-0000-7000-8000-0000000000a1',
        'active', 'medium', '00000000-0000-7000-8000-000000000001');
INSERT INTO ptl_client_action (id, action_no, client_id, matter_id, action_type, title, status, requested_by, sent_at) VALUES
  ('00000000-0000-7000-8000-000000000050', 'CA-2026-0001', '00000000-0000-7000-8000-000000000010',
   '00000000-0000-7000-8000-000000000040', 'acknowledge', 'Read the hearing note', 'sent',
   '00000000-0000-7000-8000-000000000001', now()),
  ('00000000-0000-7000-8000-000000000051', 'CA-2026-0002', '00000000-0000-7000-8000-000000000010',
   '00000000-0000-7000-8000-000000000040', 'upload', 'Send the trade licence', 'sent',
   '00000000-0000-7000-8000-000000000001', now());
INSERT INTO ptl_action_recipient (action_id, user_id) VALUES
  ('00000000-0000-7000-8000-000000000050', '00000000-0000-7000-8000-000000000002'),
  ('00000000-0000-7000-8000-000000000051', '00000000-0000-7000-8000-000000000002');
INSERT INTO doc_requirement (matter_id, name, origin, status, client_action_id)
VALUES ('00000000-0000-7000-8000-000000000040', 'Trade licence', 'staff', 'requested',
        '00000000-0000-7000-8000-000000000051');
SQL

echo "== roles and grants (firm_acme twice: the script must be idempotent)"
psql -c "CREATE ROLE legalops_api LOGIN;"
for tenant in firm_acme firm_demo firm_acme; do
  psql -d legalops_cell -v firm="$tenant" -v logins="app=legalops_api" -f /db/roles/firm_roles.sql
done

echo "== portal role: only views and portal functions"
psql -d legalops_cell <<'SQL'
BEGIN;
SET LOCAL ROLE firm_acme_portal;
SET LOCAL search_path = firm_acme, public, pg_temp;
SET LOCAL app.user_id    = '00000000-0000-7000-8000-000000000002';
SET LOCAL app.client_id  = '00000000-0000-7000-8000-000000000010';
SET LOCAL app.session_id = '00000000-0000-7000-8000-000000000030';
DO $$
DECLARE
  n  integer;
  d1 uuid;
  d2 uuid;
BEGIN
  SELECT count(*) INTO n FROM ptl_v_my_matters;
  IF n <> 1 THEN RAISE EXCEPTION 'portal sees % matters, expected 1', n; END IF;
  SELECT count(*) INTO n FROM ptl_v_actions;
  IF n <> 2 THEN RAISE EXCEPTION 'portal sees % actions, expected 2', n; END IF;

  PERFORM ptl_mark_action_viewed('00000000-0000-7000-8000-000000000050');
  PERFORM ptl_respond_action('00000000-0000-7000-8000-000000000050', 'acknowledged');

  d1 := ptl_submit_upload('00000000-0000-7000-8000-000000000051', NULL, 'Trade licence', 'quarantine/smoke/1',
                          'ap-south-1', 'kms/firm_acme/v1', 'licence.pdf', 'application/pdf', 1024, repeat('ab', 32));
  d2 := ptl_submit_upload('00000000-0000-7000-8000-000000000051', NULL, 'Trade licence', 'quarantine/smoke/1',
                          'ap-south-1', 'kms/firm_acme/v1', 'licence.pdf', 'application/pdf', 1024, repeat('ab', 32));
  IF d1 <> d2 THEN RAISE EXCEPTION 'upload retry created a second document'; END IF;
  SELECT count(*) INTO n FROM ptl_v_documents WHERE id = d1;
  IF n <> 1 THEN RAISE EXCEPTION 'client cannot see their own upload'; END IF;

  BEGIN
    PERFORM ptl_submit_upload('00000000-0000-7000-8000-000000000051', NULL, 'x', 'quarantine/smoke/2',
                              'ap-south-1', 'kms/firm_acme/v1', 'run.exe', 'application/octet-stream', 10, repeat('cd', 32));
    RAISE EXCEPTION 'an .exe upload was accepted';
  EXCEPTION WHEN invalid_parameter_value THEN NULL;
  END;

  PERFORM ptl_send_message(NULL, 'When is the next hearing?', '{}', '00000000-0000-7000-8000-000000000040', 'Next hearing');
  SELECT count(*) INTO n FROM ptl_v_messages;
  IF n <> 1 THEN RAISE EXCEPTION 'portal sees % messages, expected 1', n; END IF;

  PERFORM ptl_invite_colleague('colleague@client.example.test', 'Sample Colleague',
                               ARRAY['00000000-0000-7000-8000-000000000040']::uuid[]);
  SELECT count(*) INTO n FROM ptl_v_colleagues;
  IF n <> 2 THEN RAISE EXCEPTION 'portal sees % colleagues, expected 2', n; END IF;

  BEGIN
    PERFORM 1 FROM mat_matter LIMIT 1;
    RAISE EXCEPTION 'portal role read a table directly';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM ptl_require_context();
    RAISE EXCEPTION 'portal role can call an internal helper';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  -- A stale or foreign session sees nothing and can do nothing.
  PERFORM set_config('app.session_id', '00000000-0000-7000-8000-000000000099', true);
  SELECT count(*) INTO n FROM ptl_v_my_matters;
  IF n <> 0 THEN RAISE EXCEPTION 'unknown session still sees matters'; END IF;
  BEGIN
    PERFORM ptl_respond_action('00000000-0000-7000-8000-000000000051', 'acknowledged');
    RAISE EXCEPTION 'unknown session could respond';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END $$;
COMMIT;

SET search_path TO firm_acme, public;
DO $$
BEGIN
  IF (SELECT status FROM ptl_client_action WHERE id = '00000000-0000-7000-8000-000000000050') <> 'completed' THEN
    RAISE EXCEPTION 'acknowledge did not complete the action';
  END IF;
  IF (SELECT status FROM ptl_client_action WHERE id = '00000000-0000-7000-8000-000000000051') <> 'responded' THEN
    RAISE EXCEPTION 'upload did not mark the action responded';
  END IF;
  IF (SELECT status FROM doc_requirement WHERE client_action_id = '00000000-0000-7000-8000-000000000051') <> 'received' THEN
    RAISE EXCEPTION 'upload did not mark the expected document received';
  END IF;
  IF (SELECT visibility FROM doc_document WHERE source = 'client_portal') <> 'internal' THEN
    RAISE EXCEPTION 'a client upload was shared before review';
  END IF;
  IF (SELECT m.status FROM ptl_membership m JOIN iam_user u ON u.id = m.user_id
      WHERE u.email = 'colleague@client.example.test') <> 'pending_firm_approval' THEN
    RAISE EXCEPTION 'invited colleague skipped firm approval';
  END IF;
  IF (SELECT count(*) FROM aud_event WHERE actor_type = 'client') < 4 THEN
    RAISE EXCEPTION 'portal writes were not audited';
  END IF;
  IF (SELECT count(*) FROM sys_outbox WHERE module = 'portal') < 4 THEN
    RAISE EXCEPTION 'portal writes did not raise outbox events';
  END IF;
END $$;
SQL

echo "== app role: no hard delete, no secrets"
psql -d legalops_cell <<'SQL'
BEGIN;
SET LOCAL ROLE firm_acme_app;
SET LOCAL search_path = firm_acme, public, pg_temp;
DO $$
BEGIN
  PERFORM set_config('app.retention_run', 'on', true);   -- any role can set the GUC ...
  BEGIN
    DELETE FROM mat_matter;                               -- ... but the grant still stops it
    RAISE EXCEPTION 'app role could hard-delete a matter';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM 1 FROM iam_credential LIMIT 1;
    RAISE EXCEPTION 'app role can read credentials';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM token_hash FROM iam_session LIMIT 1;
    RAISE EXCEPTION 'app role can read session token hashes';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  PERFORM id, revoked_at FROM iam_session LIMIT 1;        -- listing sessions still works
END $$;
COMMIT;
SQL

echo "== ownership and SECURITY DEFINER hygiene"
psql -d legalops_cell <<'SQL'
DO $$
DECLARE
  bad text;
BEGIN
  SELECT string_agg(c.relname, ', ') INTO bad
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = 'firm_acme' AND c.relkind IN ('r', 'p', 'v', 'm', 'S')
    AND c.relowner <> 'firm_acme_owner'::regrole;
  IF bad IS NOT NULL THEN RAISE EXCEPTION 'not owned by firm_acme_owner: %', bad; END IF;

  SELECT string_agg(p.proname, ', ') INTO bad
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'firm_acme' AND p.prosecdef
    AND (p.proowner <> 'firm_acme_owner'::regrole
         OR NOT EXISTS (SELECT 1 FROM unnest(p.proconfig) AS c (s)
                        WHERE c.s LIKE 'search_path=%' AND c.s LIKE '%pg_temp'));
  IF bad IS NOT NULL THEN RAISE EXCEPTION 'unsafe SECURITY DEFINER functions: %', bad; END IF;

  SELECT string_agg(p.proname, ', ') INTO bad
  FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
  WHERE n.nspname = 'firm_acme' AND has_function_privilege('public', p.oid, 'EXECUTE');
  IF bad IS NOT NULL THEN RAISE EXCEPTION 'PUBLIC can execute: %', bad; END IF;
END $$;
SQL

echo "== retention: drop an expired partition, never under legal hold"
psql -d legalops_cell <<'SQL'
SET search_path TO firm_acme, public;
SET ROLE firm_acme_owner;                                   -- partitions are created as the owner
SELECT sys_ensure_month_partitions('kn_usage_event', date '2024-01-01', 1);
RESET ROLE;
INSERT INTO kn_usage_event (occurred_at, user_id, event_type)
VALUES ('2024-01-15', '00000000-0000-7000-8000-000000000001', 'search');
INSERT INTO legal_hold (id, scope_type, scope_id, reason, placed_by)
VALUES ('00000000-0000-7000-8000-000000000060', 'user', '00000000-0000-7000-8000-000000000001',
        'Sample hold', '00000000-0000-7000-8000-000000000001');
INSERT INTO retention_run (id, record_type, cutoff, status)
VALUES ('00000000-0000-7000-8000-000000000070', 'kn_usage_event', now(), 'approved');

BEGIN;
SET LOCAL ROLE firm_acme_retention;
SET LOCAL search_path = firm_acme, public, pg_temp;
DO $$
BEGIN
  BEGIN
    PERFORM sys_drop_expired_partition('kn_usage_event_p202401', '00000000-0000-7000-8000-000000000070');
    RAISE EXCEPTION 'a partition under legal hold was dropped';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE '%legal hold%' THEN RAISE; END IF;
  END;
  BEGIN
    PERFORM sys_drop_expired_partition('kn_usage_event_default', '00000000-0000-7000-8000-000000000070');
    RAISE EXCEPTION 'the DEFAULT partition was dropped';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM NOT LIKE '%DEFAULT partition%' THEN RAISE; END IF;
  END;
END $$;
COMMIT;

UPDATE legal_hold SET released_at = now(), released_by = '00000000-0000-7000-8000-000000000001',
                      release_reason = 'Sample release'
WHERE id = '00000000-0000-7000-8000-000000000060';

BEGIN;
SET LOCAL ROLE firm_acme_retention;
SET LOCAL search_path = firm_acme, public, pg_temp;
SELECT sys_drop_expired_partition('kn_usage_event_p202401', '00000000-0000-7000-8000-000000000070') AS dropped;
COMMIT;
DO $$ BEGIN
  IF to_regclass('firm_acme.kn_usage_event_p202401') IS NOT NULL THEN RAISE EXCEPTION 'partition still there'; END IF;
END $$;
SQL

echo "OK: all DDL applied and smoke checks passed"
