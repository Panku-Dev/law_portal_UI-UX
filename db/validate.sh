#!/usr/bin/env bash
# =============================================================================
# Apply every DDL file to a throwaway MySQL 8.4 container and run smoke checks.
# Usage: bash db/validate.sh            (needs Docker running)
# All data used here is sample data.
# =============================================================================
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
NAME="legalops-my-check"
IMAGE="mysql:8.4"
ROOTPW="check"
OWNERPW="owner-check-pw"

docker rm -f "$NAME" >/dev/null 2>&1 || true
docker run -d --name "$NAME" -e MYSQL_ROOT_PASSWORD="$ROOTPW" "$IMAGE" \
  --log-bin-trust-function-creators=1 --default-time-zone=+00:00 --activate-all-roles-on-login=OFF >/dev/null
trap 'docker rm -f "$NAME" >/dev/null 2>&1 || true' EXIT

# The image starts a temporary server for initialisation first; wait for the real one.
until docker logs "$NAME" 2>&1 | grep -q "port: 3306  MySQL Community Server"; do sleep 1; done
# Time zone tables: sys_firm_today() works out "today" in the firm's time zone.
docker exec -e MYSQL_PWD="$ROOTPW" "$NAME" sh -c 'mysql_tzinfo_to_sql /usr/share/zoneinfo 2>/dev/null | mysql -uroot mysql' \
  || { echo "FAIL: could not load time zone tables" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
# as <user> <password> [mysql args...]   (stdin passes through)
as()   { local u="$1" p="$2"; shift 2
         docker exec -i -e MYSQL_PWD="$p" "$NAME" mysql --default-character-set=utf8mb4 -u"$u" "$@"; }
root() { as root "$ROOTPW" "$@"; }
q()    { root -N -B firm_acme -e "$1"; }                     # one value, as root
fail() { echo "FAIL: $*" >&2; exit 1; }
expect() {                                                    # expect <want> <label> <command...>
  local want="$1" label="$2" got; shift 2
  got="$("$@")" || fail "$label: command failed"
  [ "$got" = "$want" ] || fail "$label: got '$got', expected '$want'"
}
must_fail() {                                                 # must_fail <pattern> <label> <command...>
  local pattern="$1" label="$2" out; shift 2
  if out="$("$@" 2>&1)"; then fail "$label: was allowed"; fi
  grep -q -- "$pattern" <<<"$out" || fail "$label: unexpected error: $out"
}
id() { printf "UUID_TO_BIN('00000000-0000-7000-8000-%012d')" "$1"; }   # sample ids

export MYSQL="docker exec -i -e MYSQL_PWD=$ROOTPW $NAME mysql --default-character-set=utf8mb4 -uroot"

# ---------------------------------------------------------------------------
echo "== control plane (miaki_control)"
root -e "CREATE DATABASE miaki_control CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"
root miaki_control < "$HERE/control/00_control_plane.sql"
root miaki_control < "$HERE/control/10_seed_plans.sql"
ctl_before="$(root -N -B miaki_control -e "SELECT (SELECT COUNT(*) FROM plan), (SELECT COUNT(*) FROM plan_module), (SELECT COUNT(*) FROM addon)")"
root miaki_control < "$HERE/control/10_seed_plans.sql"
ctl_after="$(root -N -B miaki_control -e "SELECT (SELECT COUNT(*) FROM plan), (SELECT COUNT(*) FROM plan_module), (SELECT COUNT(*) FROM addon)")"
[ "$ctl_before" = "$ctl_after" ] || fail "control plan seed is not idempotent: $ctl_before vs $ctl_after"
expect "3	21	2" "control plan seed counts" echo "$ctl_after"
root miaki_control -e "CALL ctl_ensure_month_partitions('audit_event', CURRENT_DATE, 3);
  INSERT INTO audit_event (action, entity_type, summary) VALUES ('smoke.test', 'firm', 'smoke test')"
must_fail "append-only" "console audit update" root miaki_control -e "UPDATE audit_event SET summary = 'changed'"

# Control roles and grants (twice: must be idempotent)
root -e "CREATE USER miaki_router_api IDENTIFIED BY 'router-check-pw';
         CREATE USER miaki_console_api IDENTIFIED BY 'console-check-pw';"
"$HERE/roles/apply.sh" control-grants "router=miaki_router_api,console=miaki_console_api"
"$HERE/roles/apply.sh" control-grants "router=miaki_router_api,console=miaki_console_api" >/dev/null
must_fail "already holds" "one control login, two roles" "$HERE/roles/apply.sh" control-grants "console=miaki_router_api"

# Router role: read-only on firm, tenant_placement, firm_setup_flag
must_fail "denied" "router without SET ROLE" as miaki_router_api router-check-pw -e "SELECT 1 FROM miaki_control.firm LIMIT 1"
RTR="SET ROLE 'miaki_router'; USE miaki_control;"
rtr() { as miaki_router_api router-check-pw -N -B -e "$RTR $1"; }
expect 0 "router reads firm" rtr "SELECT COUNT(*) FROM firm"
must_fail "denied" "router inserts into firm" rtr "INSERT INTO firm (firm_code, legal_name, display_name) VALUES ('bad', 'Bad', 'Bad')"
must_fail "denied" "router reads staff" rtr "SELECT COUNT(*) FROM staff"

# Console role: SELECT/INSERT/UPDATE, no UPDATE on append-only, no DELETE anywhere
must_fail "denied" "console without SET ROLE" as miaki_console_api console-check-pw -e "SELECT 1 FROM miaki_control.firm LIMIT 1"
CTL="SET ROLE 'miaki_console_app'; USE miaki_control;"
ctl() { as miaki_console_api console-check-pw -N -B -e "$CTL $1"; }
ctl "INSERT INTO staff (id, email, full_name, status) VALUES ($(id 500), 'smoke@miaki.test', 'Smoke Staff', 'active');
     INSERT INTO firm (id, firm_code, legal_name, display_name) VALUES ($(id 501), 'smoke', 'Smoke Law', 'Smoke');
     INSERT INTO audit_event (action, entity_type, summary) VALUES ('smoke.console', 'firm', 'console audit')" \
  || fail "console insert failed"
must_fail "denied" "console updates audit_event" ctl "UPDATE audit_event SET summary = 'x'"
must_fail "denied" "console deletes from firm" ctl "DELETE FROM firm WHERE id = $(id 501)"

# provision_job: at most one active (pending/running) job per firm + kind
ctl "INSERT INTO provision_job (id, firm_id, kind, status, requested_by)
     VALUES ($(id 510), $(id 501), 'create_firm', 'pending', $(id 500))" || fail "first provision_job insert"
must_fail "Duplicate entry" "second pending provision_job for same firm" \
  ctl "INSERT INTO provision_job (id, firm_id, kind, status, requested_by)
       VALUES ($(id 511), $(id 501), 'create_firm', 'pending', $(id 500))"
ctl "UPDATE provision_job SET status = 'running' WHERE id = $(id 510)" || fail "mark provision_job running"
must_fail "Duplicate entry" "pending provision_job while one is running" \
  ctl "INSERT INTO provision_job (id, firm_id, kind, status, requested_by)
       VALUES ($(id 512), $(id 501), 'create_firm', 'pending', $(id 500))"
ctl "UPDATE provision_job SET status = 'failed', last_error = 'boom' WHERE id = $(id 510)" || fail "mark provision_job failed"
ctl "INSERT INTO provision_job (id, firm_id, kind, status, requested_by)
     VALUES ($(id 513), $(id 501), 'create_firm', 'pending', $(id 500))" || fail "new provision_job after failure"
must_fail "denied" "console deletes provision_job" ctl "DELETE FROM provision_job WHERE id = $(id 510)"

# ---------------------------------------------------------------------------
echo "== firm databases (two tenants, to prove database-per-firm isolation)"
for code in acme demo; do
  firm="firm_$code"
  echo "-- $firm"
  "$HERE/roles/apply.sh" bootstrap "$code"
  "$HERE/roles/apply.sh" bootstrap "$code" >/dev/null           # idempotent
  FIRM_OWNER_PASSWORD="$OWNERPW" "$HERE/roles/apply.sh" unlock-owner "$code" >/dev/null
  for f in "$HERE"/firm/[0-9]*.sql; do
    as "${firm}_owner" "$OWNERPW" "$firm" < "$f" || fail "$(basename "$f") did not apply to $firm"
  done
  # The seed must be safe to run again.
  before="$(as "${firm}_owner" "$OWNERPW" -N -B "$firm" -e "SELECT (SELECT COUNT(*) FROM iam_role), (SELECT COUNT(*) FROM cfg_code), (SELECT COUNT(*) FROM cfg_retention_policy), (SELECT COUNT(*) FROM cfg_status_transition)")"
  as "${firm}_owner" "$OWNERPW" "$firm" < "$HERE/firm/20_seed_starter_pack.sql"
  after="$(as "${firm}_owner" "$OWNERPW" -N -B "$firm" -e "SELECT (SELECT COUNT(*) FROM iam_role), (SELECT COUNT(*) FROM cfg_code), (SELECT COUNT(*) FROM cfg_retention_policy), (SELECT COUNT(*) FROM cfg_status_transition)")"
  [ "$before" = "$after" ] || fail "seed is not idempotent on $firm: $before vs $after"
  # Monthly job (runs as the owner), plus an old month for the retention test.
  as "${firm}_owner" "$OWNERPW" "$firm" -e "
    CALL sys_ensure_month_partitions('aud_event', CURRENT_DATE, 3);
    CALL sys_ensure_month_partitions('kn_usage_event', '2024-01-01', 1);"
  "$HERE/roles/apply.sh" lock-owner "$code" >/dev/null       # from here on the owner is locked
done
expect "MTR-2026-0001" "sys_next_ref" q "SELECT sys_next_ref('MTR', '2026', 4)"

# ---------------------------------------------------------------------------
echo "== smoke checks"
must_fail "Hard delete is not allowed" "hard delete" root firm_acme -e "
  INSERT INTO cfg_practice_area (code, name) VALUES ('corp', 'Corporate');
  DELETE FROM cfg_practice_area WHERE code = 'corp'"
root firm_acme -e "INSERT INTO aud_event (category, action, actor_type, entity_type, summary)
                  VALUES ('business', 'test.created', 'system', 'test', 'smoke test')"
must_fail "append-only" "audit update" root firm_acme -e "UPDATE aud_event SET summary = 'changed'"
must_fail "append-only" "audit delete" root firm_acme -e "DELETE FROM aud_event"
[ "$(q "SELECT COUNT(*) > 0 FROM cfg_change_log")" = 1 ] || fail "config changes were not logged"
[ "$(q "SELECT COUNT(*) > 0 FROM cfg_status_transition WHERE workflow_code = 'matter'")" = 1 ] || fail "no matter workflow"

# ---------------------------------------------------------------------------
echo "== portal sample data (sample only, firm_acme)"
root firm_acme <<SQL
INSERT INTO cfg_practice_area (id, code, name) VALUES ($(id 161), 'lit', 'Litigation');
INSERT INTO cfg_matter_type (id, code, name) VALUES ($(id 162), 'civil_suit', 'Civil suit');
INSERT INTO iam_user (id, user_type, status, full_name, email) VALUES
  ($(id 1), 'staff',  'active', 'Sample Lawyer',       'lawyer@example.test'),
  ($(id 3), 'staff',  'active', 'Sample Partner',      'partner@example.test'),
  ($(id 2), 'client', 'active', 'Sample Client Admin', 'admin@client.example.test');
INSERT INTO crm_client (id, client_no, legal_name, display_name, relationship_partner_id)
VALUES ($(id 10), 'CL-0001', 'Sample Client Ltd', 'Sample Client', $(id 1));
INSERT INTO ptl_membership (id, user_id, client_id, portal_role, matter_scope, status, approved_by, approved_at)
VALUES ($(id 20), $(id 2), $(id 10), 'client_admin', 'all', 'active', $(id 1), NOW(6));
INSERT INTO iam_session (id, user_id, token_hash, portal, idle_expires_at, absolute_expires_at)
VALUES ($(id 30), $(id 2), 'smoke-token-hash', 'client_portal', NOW(6) + INTERVAL 30 MINUTE, NOW(6) + INTERVAL 12 HOUR);
INSERT INTO mat_matter (id, matter_no, client_id, title, matter_type_id, practice_area_id, stage, priority, lead_user_id)
VALUES ($(id 40), 'MTR-2026-0001', $(id 10), 'Sample suit', $(id 162), $(id 161), 'active', 'medium', NULL),
       ($(id 41), 'MTR-2026-0002', $(id 10), 'Second suit', $(id 162), $(id 161), 'active', 'low', NULL);
INSERT INTO mat_team_member (matter_id, user_id, role, assignment_reason, reason_source, assigned_by)
VALUES ($(id 40), $(id 1), 'lead', 'Sample assignment', 'assign', $(id 3));
INSERT INTO ptl_client_action (id, action_no, client_id, matter_id, action_type, title, status, requested_by, sent_at) VALUES
  ($(id 50), 'CA-2026-0001', $(id 10), $(id 40), 'acknowledge', 'Read the hearing note', 'sent', $(id 1), NOW(6)),
  ($(id 51), 'CA-2026-0002', $(id 10), $(id 40), 'upload', 'Send the trade licence', 'sent', $(id 1), NOW(6));
INSERT INTO ptl_client_action (id, action_no, client_id, matter_id, action_type, title, subject_ref, status, requested_by, sent_at)
VALUES ($(id 52), 'CA-2026-0003', $(id 10), $(id 40), 'approve', 'Approve the reply draft',
        JSON_OBJECT('document_id', 'd1', 'version_no', 2), 'sent', $(id 1), NOW(6));
INSERT INTO ptl_action_recipient (action_id, user_id) VALUES ($(id 50), $(id 2)), ($(id 51), $(id 2)), ($(id 52), $(id 2));
INSERT INTO doc_requirement (matter_id, name, origin, status, client_action_id)
VALUES ($(id 40), 'Trade licence', 'staff', 'requested', $(id 51));
INSERT INTO ntf_notification (id, event_type, recipient_id, audience, channel, title, status, sent_at)
VALUES ($(id 80), 'action.requested', $(id 2), 'client', 'in_app', 'New request from your lawyer', 'sent', NOW(6));
SQL

# ---------------------------------------------------------------------------
echo "== roles and grants (firm_acme twice: the script must be idempotent)"
# One login per firm role: a login never holds two roles, so SET ROLE ALL cannot cross firms.
root -e "CREATE USER legalops_api IDENTIFIED BY 'api-check-pw';
         CREATE USER legalops_portal_api IDENTIFIED BY 'portal-check-pw';
         CREATE USER legalops_retention IDENTIFIED BY 'retention-check-pw';
         CREATE USER demo_api IDENTIFIED BY 'demo-check-pw';
         CREATE USER demo_portal_api IDENTIFIED BY 'demo-portal-check-pw';"
"$HERE/roles/apply.sh" grants acme "app=legalops_api,portal=legalops_portal_api,retention=legalops_retention"
"$HERE/roles/apply.sh" grants demo "app=demo_api,portal=demo_portal_api"
"$HERE/roles/apply.sh" grants acme "app=legalops_api,portal=legalops_portal_api,retention=legalops_retention"
must_fail "already holds" "one login, two firms" "$HERE/roles/apply.sh" grants demo "app=legalops_api"
must_fail "already holds" "one login, two roles" "$HERE/roles/apply.sh" grants acme "portal=legalops_api"
must_fail "denied" "SET ROLE ALL stays in its firm" \
  as legalops_api api-check-pw -e "SET ROLE ALL; SELECT 1 FROM firm_demo.iam_role LIMIT 1"

# ---------------------------------------------------------------------------
echo "== portal role: only views and portal procedures"
CTX="SET ROLE 'firm_acme_portal'; USE firm_acme;
     SET @app_user_id = $(id 2), @app_client_id = $(id 10), @app_session_id = $(id 30),
         @app_session_token_hash = 'smoke-token-hash', @app_request_id = 'smoke';"
portal() { as legalops_portal_api portal-check-pw -N -B -e "$CTX $1"; }

must_fail "denied" "login without SET ROLE" as legalops_portal_api portal-check-pw -e "SELECT 1 FROM firm_acme.ptl_v_my_matters"
expect 2 "my matters" portal "SELECT COUNT(*) FROM ptl_v_my_matters"
expect 0 "session ids without the cookie's token hash" portal "SET @app_session_token_hash = 'guessed';
  SELECT COUNT(*) FROM ptl_v_my_matters"
expect 3 "my actions" portal "SELECT COUNT(*) FROM ptl_v_actions"
expect 1 "acknowledge" portal "CALL ptl_mark_action_viewed($(id 50));
  CALL ptl_respond_action($(id 50), 'acknowledged', NULL, NULL, @r); SELECT @r IS NOT NULL"
expect "1	1" "upload + retry" portal "
  CALL ptl_submit_upload($(id 51), NULL, 'Trade licence', 'quarantine/smoke/1', 'ap-south-1', 'kms/firm_acme/v1',
                         'licence.pdf', 'application/pdf', 1024, REPEAT('ab', 32), NULL, @d1);
  CALL ptl_submit_upload($(id 51), NULL, 'Trade licence', 'quarantine/smoke/1', 'ap-south-1', 'kms/firm_acme/v1',
                         'licence.pdf', 'application/pdf', 1024, REPEAT('ab', 32), NULL, @d2);
  SELECT @d1 = @d2, (SELECT COUNT(*) FROM ptl_v_documents WHERE id = @d1)"
must_fail "(22023)" ".exe upload" portal "
  CALL ptl_submit_upload($(id 51), NULL, 'x', 'quarantine/smoke/2', 'ap-south-1', 'kms/firm_acme/v1',
                         'run.exe', 'application/octet-stream', 10, REPEAT('cd', 32), NULL, @d3)"
expect 1 "message" portal "CALL ptl_send_message(NULL, 'When is the next hearing?', NULL, $(id 40), 'Next hearing', @m);
  SELECT COUNT(*) FROM ptl_v_messages"
expect 2 "invite colleague" portal "
  CALL ptl_invite_colleague('colleague@client.example.test', 'Sample Colleague',
                            JSON_ARRAY('00000000-0000-7000-8000-000000000040'), @c);
  SELECT COUNT(*) FROM ptl_v_colleagues"
expect pending_firm_approval "colleague needs firm approval" portal "SELECT status FROM ptl_v_colleagues WHERE email = 'colleague@client.example.test'"
expect 2 "request a call" portal "CALL ptl_request_call($(id 40), 'Tomorrow 10:00', 'Discuss the hearing', @t);
  SELECT COUNT(*) FROM ptl_v_threads"
expect 1 "mark message read (twice)" portal "SELECT id INTO @m FROM ptl_v_messages ORDER BY sent_at LIMIT 1;
  CALL ptl_mark_message_read(@m); CALL ptl_mark_message_read(@m);
  SELECT read_by_me FROM ptl_v_messages WHERE id = @m"
portal "CALL ptl_mark_updates_read(NULL)" || fail "mark all updates read"
expect "1	0" "mark notifications read" portal "
  CALL ptl_mark_notifications_read(JSON_ARRAY('00000000-0000-7000-8000-000000000080'));
  SELECT COUNT(*), SUM(read_at IS NULL) FROM ptl_v_notifications"
expect "+8801700000000" "update profile" portal "CALL ptl_update_profile('Sample Client Admin', '+8801700000000');
  SELECT phone FROM ptl_v_profile"
expect 1 "notification preference (twice)" portal "
  CALL ptl_set_notification_preference('action.requested', 'in_app', FALSE);
  CALL ptl_set_notification_preference('action.requested', 'in_app', TRUE);
  SELECT COUNT(*) FROM firm_acme.ptl_v_preferences WHERE event_type = 'action.requested' AND channel = 'in_app' AND enabled"
must_fail "(22023)" "notification channel" portal "CALL ptl_set_notification_preference('action.requested', 'sms', TRUE)"
COLLEAGUE="SELECT membership_id INTO @c FROM ptl_v_colleagues WHERE email = 'colleague@client.example.test';"
must_fail "(22023)" "approve without the version seen" portal "CALL ptl_respond_action($(id 52), 'approved', NULL, NULL, @r)"
must_fail "(55000)" "approve a version that is no longer current" portal "
  CALL ptl_respond_action($(id 52), 'approved', NULL, JSON_OBJECT('document_id', 'd1', 'version_no', 1), @r)"
expect 1 "approve the version seen" portal "
  CALL ptl_respond_action($(id 52), 'approved', NULL, JSON_OBJECT('document_id', 'd1', 'version_no', 2), @r); SELECT @r IS NOT NULL"
expect 1 "colleague matters: remove then restore" portal "$COLLEAGUE
  CALL ptl_set_colleague_matters(@c, JSON_ARRAY());
  CALL ptl_set_colleague_matters(@c, JSON_ARRAY('00000000-0000-7000-8000-000000000040'));
  SELECT matter_count FROM ptl_v_colleagues WHERE membership_id = @c"
must_fail "(42501)" "colleague gets a matter the admin cannot see" portal "$COLLEAGUE
  CALL ptl_set_colleague_matters(@c, JSON_ARRAY('00000000-0000-7000-8000-000000000999'))"
expect 1 "remove colleague" portal "$COLLEAGUE CALL ptl_remove_colleague(@c, 'Left the company');
  SELECT COUNT(*) FROM ptl_v_colleagues"
must_fail "denied" "portal reads a table" portal "SELECT 1 FROM mat_matter LIMIT 1"
must_fail "denied" "portal calls an internal routine" portal "CALL ptl_i_context(@a, @b, @c, @d, @e)"
must_fail "denied" "portal reads another firm" portal "SELECT 1 FROM firm_demo.ptl_v_my_matters"
# A stale or foreign session sees nothing and can do nothing.
CTX="${CTX/$(id 30)/$(id 99)}"
expect 0 "unknown session sees matters" portal "SELECT COUNT(*) FROM ptl_v_my_matters"
must_fail "(42501)" "unknown session responds" portal "CALL ptl_respond_action($(id 51), 'acknowledged', NULL, NULL, @r)"

echo "== portal post-state"
expect completed   "acknowledge completes the action" q "SELECT status FROM ptl_client_action WHERE id = $(id 50)"
expect responded   "upload marks the action responded" q "SELECT status FROM ptl_client_action WHERE id = $(id 51)"
expect received    "upload marks the document received" q "SELECT status FROM doc_requirement WHERE client_action_id = $(id 51)"
expect internal    "client upload is internal until reviewed" q "SELECT visibility FROM doc_document WHERE source = 'client_portal'"
expect removed     "removed colleague stays on record" q "SELECT m.status FROM ptl_membership m JOIN iam_user u ON u.id = m.user_id WHERE u.email = 'colleague@client.example.test'"
expect 1 "portal writes are audited" q "SELECT COUNT(*) >= 4 FROM aud_event WHERE actor_type = 'client'"
expect 1 "portal writes raise outbox events" q "SELECT COUNT(*) >= 4 FROM sys_outbox WHERE module = 'portal'"

# ---------------------------------------------------------------------------
echo "== app role: no hard delete, no secrets"
APP="SET ROLE 'firm_acme_app'; USE firm_acme; SET @app_user_id = $(id 1);"
app() { as legalops_api api-check-pw -N -B -e "$APP $1"; }
must_fail "denied" "login without SET ROLE" as legalops_api api-check-pw -e "SELECT 1 FROM firm_acme.mat_matter"
must_fail "denied" "app hard delete" app "SET @app_retention_run = 'on'; DELETE FROM mat_matter"
must_fail "denied" "app reads credentials" app "SELECT 1 FROM iam_credential LIMIT 1"
must_fail "denied" "app reads token hashes" app "SELECT token_hash FROM iam_session LIMIT 1"
expect 1 "app lists sessions" app "SELECT COUNT(*) FROM iam_session WHERE revoked_at IS NULL AND id = $(id 30)"
expect 2 "app sees the matters" app "SELECT COUNT(*) FROM mat_matter"
app "DELETE FROM ptl_action_recipient WHERE action_id = $(id 99)" || fail "app cannot undo a link"
must_fail "denied" "app runs maintenance" app "CALL sys_drop_expired_partition('kn_usage_event', 'p202401', $(id 70))"

# ---------------------------------------------------------------------------
echo "== access: role assignment scope, archived roles"
root firm_acme <<SQL
INSERT INTO iam_user (id, user_type, status, full_name, email) VALUES ($(id 4), 'staff', 'active', 'Scoped Reviewer', 'scoped@example.test');
INSERT INTO iam_user_role (user_id, role_id, scope_type, scope_id)
SELECT $(id 4), id, 'matter', $(id 40) FROM iam_role WHERE code = 'management';
INSERT INTO iam_user_role (user_id, role_id, scope_type) SELECT $(id 1), id, 'firm' FROM iam_role WHERE code = 'lead_counsel';
SQL
expect 0 "no role, no matters" q "SELECT COUNT(*) FROM acl_v_visible_matter WHERE user_id = $(id 3)"
expect 1 "a role given for one matter reaches only that matter" q "SELECT COUNT(*) FROM acl_v_visible_matter WHERE user_id = $(id 4)"
expect 1 "assigned scope: lead sees only the matter they lead" q "SELECT COUNT(*) FROM acl_v_visible_matter WHERE user_id = $(id 1)"
root firm_acme -e "SET @app_user_id = $(id 3); UPDATE iam_role SET archived_at = NOW(6), archive_reason = 'test' WHERE code = 'management'"
expect 0 "an archived role grants nothing" q "SELECT COUNT(*) FROM acl_v_visible_matter WHERE user_id = $(id 4)"
root firm_acme -e "SET @app_user_id = $(id 3); UPDATE iam_role SET archived_at = NULL, archive_reason = NULL WHERE code = 'management'"

# ---------------------------------------------------------------------------
echo "== records that never change"
must_fail "never changes" "app swaps a stored file" app "UPDATE doc_version SET storage_ref = 'other/x' WHERE uploader_type = 'client'"
app "UPDATE doc_version SET scan_status = 'clean', scanned_at = NOW(6) WHERE uploader_type = 'client'" || fail "scan result cannot be recorded"
must_fail "Cannot add or update a child row" "current version of another document" root firm_acme -e "
  INSERT INTO doc_document (id, title, context_type, context_id, matter_id, visibility, status, source)
  VALUES ($(id 95), 'Other', 'matter', $(id 40), $(id 40), 'internal', 'received', 'staff_upload');
  UPDATE doc_document SET current_version_id = (SELECT id FROM doc_version LIMIT 1) WHERE id = $(id 95)"
must_fail "Check constraint" "AI document without the AI flag" root firm_acme -e "
  INSERT INTO doc_document (title, context_type, context_id, visibility, status, source, is_ai_generated)
  VALUES ('Draft', 'matter', $(id 40), 'client_visible', 'received', 'ai_generated', false)"
app "INSERT INTO ptl_client_update (id, matter_id, client_id, subject, ai_draft, body, approved_body, status, prepared_by, approved_by, approved_at, sent_at)
     VALUES ($(id 90), $(id 40), $(id 10), 'Update', REPEAT('a', 400), 'Body', 'Approved text', 'approved_sent', $(id 1), $(id 1), NOW(6), NOW(6))" \
  || fail "a long AI draft could not be stored"
must_fail "cannot change" "app rewrites a sent update" app "UPDATE ptl_client_update SET approved_body = 'Changed' WHERE id = $(id 90)"
app "UPDATE ptl_client_update SET status = 'withdrawn' WHERE id = $(id 90)" || fail "a sent update cannot be withdrawn"
app "UPDATE msg_message SET body = 'Edited text' WHERE sender_side = 'client' LIMIT 1" || fail "message edit"
expect 1 "an edited message keeps its earlier text" q "SELECT COUNT(*) FROM msg_message_revision"

# ---------------------------------------------------------------------------
echo "== matter workflow, lead and tasks"
must_fail "reason" "status change without a reason" app "UPDATE mat_matter SET sub_status = 'on_hold' WHERE id = $(id 40)"
app "SET @app_change_reason = 'Client asked to pause'; UPDATE mat_matter SET sub_status = 'on_hold' WHERE id = $(id 40)" \
  || fail "allowed status change refused"
expect 1 "status change wrote its history" q "SELECT COUNT(*) FROM mat_status_history WHERE matter_id = $(id 40)"
must_fail "does not allow" "transition outside the workflow" app "SET @app_change_reason = 'x';
  UPDATE mat_matter SET stage = 'closed', sub_status = NULL, completed_at = NOW(6), closed_at = NOW(6), outcome = 'won' WHERE id = $(id 41)"
must_fail "matter team" "lead set directly" app "UPDATE mat_matter SET lead_user_id = $(id 3) WHERE id = $(id 41)"
expect 1 "lead follows the team" q "SELECT lead_user_id = $(id 1) FROM mat_matter WHERE id = $(id 40)"
app "INSERT INTO tsk_task (id, context_type, context_id, matter_id, title, owner_id, due_at) VALUES
       ($(id 200), 'matter', $(id 40), $(id 40), 'A', $(id 1), NOW(6)), ($(id 201), 'matter', $(id 40), $(id 40), 'B', $(id 1), NOW(6));
     INSERT INTO tsk_dependency (task_id, depends_on_task_id) VALUES ($(id 200), $(id 201))" || fail "task dependency"
must_fail "wait for itself" "task dependency cycle" app "INSERT INTO tsk_dependency (task_id, depends_on_task_id) VALUES ($(id 201), $(id 200))"
app "INSERT INTO int_request (intake_no, source_types, client_name_raw, request_html) VALUES ('INT-2026-0001', JSON_ARRAY('email'), 'x', REPEAT('a', 5000))" \
  || fail "a long pasted request could not be stored"
expect "$(TZ=Asia/Dhaka date +%F)" "today in the firm's time zone" q "SELECT sys_firm_today()"
must_fail "Check constraint" "all-day event without its date" root firm_acme -e "
  INSERT INTO cal_event (event_type, title, starts_at, all_day) VALUES ('deadline', 'x', NOW(6), true)"

# ---------------------------------------------------------------------------
echo "== definer and privilege hygiene"
for firm in firm_acme firm_demo; do
  bad="$(root -N -B -e "
    SELECT CONCAT('routine ', ROUTINE_NAME) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = '$firm' AND DEFINER <> '${firm}_owner@%'
    UNION ALL SELECT CONCAT('view ', TABLE_NAME) FROM information_schema.VIEWS WHERE TABLE_SCHEMA = '$firm' AND DEFINER <> '${firm}_owner@%'
    UNION ALL SELECT CONCAT('trigger ', TRIGGER_NAME) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = '$firm' AND DEFINER <> '${firm}_owner@%'
    UNION ALL SELECT CONCAT('database grant to ', User) FROM mysql.db WHERE Db = '$firm' AND User <> '${firm}_owner'")"
  [ -z "$bad" ] || fail "$firm hygiene: $bad"
done

# ---------------------------------------------------------------------------
echo "== retention: drop an expired partition, never under legal hold"
root firm_acme <<SQL
INSERT INTO kn_usage_event (occurred_at, user_id, event_type) VALUES ('2024-01-15', $(id 1), 'search');
INSERT INTO legal_hold (id, scope_type, scope_id, reason, placed_by) VALUES ($(id 60), 'user', $(id 1), 'Sample hold', $(id 1));
SQL
# Four-eyes: the run is a draft; one person asks, another approves.
must_fail "starts as a draft" "run created already approved" app "
  INSERT INTO retention_run (id, record_type, cutoff, status) VALUES ($(id 71), 'kn_usage_event', NOW(6), 'approved')"
app "INSERT INTO retention_run (id, record_type, cutoff) VALUES ($(id 70), 'kn_usage_event', NOW(6));
     INSERT INTO wf_approval_request (id, request_type, subject_type, subject_id, reason, requested_by)
     VALUES ($(id 72), 'retention_run', 'retention_run', $(id 70), 'Usage events past retention', $(id 1))" || fail "retention request"
must_fail "second person" "run approved without approval" app "UPDATE retention_run SET status = 'approved' WHERE id = $(id 70)"
must_fail "signed-in user" "approval decided in someone else's name" app "
  UPDATE wf_approval_request SET status = 'approved', decided_by = $(id 3) WHERE id = $(id 72)"
must_fail "(42501)\|Check constraint" "self-approval" app "
  UPDATE wf_approval_request SET status = 'approved', decided_by = $(id 1) WHERE id = $(id 72)"
as legalops_api api-check-pw -e "SET ROLE 'firm_acme_app'; USE firm_acme; SET @app_user_id = $(id 3);
  UPDATE wf_approval_request SET status = 'approved', decided_by = $(id 3) WHERE id = $(id 72);
  UPDATE retention_run SET status = 'approved', approval_id = $(id 72) WHERE id = $(id 70)" || fail "second person could not approve"
must_fail "cannot change" "decided approval reopened" app "UPDATE wf_approval_request SET status = 'pending' WHERE id = $(id 72)"
RET="SET ROLE 'firm_acme_retention'; USE firm_acme; SET @app_retention_run = 'on';"
ret() { as legalops_retention retention-check-pw -N -B -e "$RET $1"; }
must_fail "legal hold" "drop under legal hold" ret "CALL sys_drop_expired_partition('kn_usage_event', 'p202401', $(id 70))"
must_fail "pmax"       "drop pmax"             ret "CALL sys_drop_expired_partition('kn_usage_event', 'pmax', $(id 70))"
must_fail "(55000)"    "drop a current month"  ret "CALL sys_drop_expired_partition('aud_event', CONCAT('p', DATE_FORMAT(CURRENT_DATE, '%Y%m')), $(id 70))"
ret "CALL sys_list_expired_partitions()" | grep -q "^kn_usage_event	p202401	" || fail "expired partition not listed"
must_fail "denied" "retention role releases a hold" ret "UPDATE legal_hold SET released_at = NOW(6), release_reason = 'x' WHERE id = $(id 60)"
must_fail "denied" "retention role shortens a policy" ret "UPDATE cfg_retention_policy SET retain_months = 1"
must_fail "signed-in user" "hold released in someone else's name" app "
  UPDATE legal_hold SET released_at = NOW(6), released_by = $(id 3), release_reason = 'x' WHERE id = $(id 60)"
must_fail "only be released" "hold rewritten" app "UPDATE legal_hold SET scope_id = $(id 99) WHERE id = $(id 60)"
app "UPDATE legal_hold SET released_at = NOW(6), released_by = $(id 1), release_reason = 'Sample release' WHERE id = $(id 60)" \
  || fail "hold could not be released"
ret "CALL sys_drop_expired_partition('kn_usage_event', 'p202401', $(id 70))" || fail "expired partition was not dropped"
expect 0 "partition gone" q "SELECT COUNT(*) FROM information_schema.PARTITIONS WHERE TABLE_SCHEMA = 'firm_acme' AND TABLE_NAME = 'kn_usage_event' AND PARTITION_NAME = 'p202401'"
expect running "run marked running" q "SELECT status FROM retention_run WHERE id = $(id 70)"
expect 1 "drop audited" q "SELECT COUNT(*) FROM aud_event WHERE action = 'retention.partition_dropped'"

echo "OK: all DDL applied and smoke checks passed"
