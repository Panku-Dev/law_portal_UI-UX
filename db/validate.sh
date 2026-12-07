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

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
# as <user> <password> [mysql args...]   (stdin passes through)
as()   { local u="$1" p="$2"; shift 2
         docker exec -i -e MYSQL_PWD="$p" "$NAME" mysql --default-character-set=utf8mb4 -u"$u" "$@"; }
root() { as root "$ROOTPW" "$@"; }
q()    { root -N -B firm_sna -e "$1"; }                     # one value, as root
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
root miaki_control -e "CALL ctl_ensure_month_partitions('audit_event', CURRENT_DATE, 3);
  INSERT INTO audit_event (action, entity_type, summary) VALUES ('smoke.test', 'firm', 'smoke test')"
must_fail "append-only" "console audit update" root miaki_control -e "UPDATE audit_event SET summary = 'changed'"

# ---------------------------------------------------------------------------
echo "== firm databases (two tenants, to prove database-per-firm isolation)"
for code in sna demo; do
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
must_fail "Hard delete is not allowed" "hard delete" root firm_sna -e "
  INSERT INTO cfg_practice_area (code, name) VALUES ('corp', 'Corporate');
  DELETE FROM cfg_practice_area WHERE code = 'corp'"
root firm_sna -e "INSERT INTO aud_event (category, action, actor_type, entity_type, summary)
                  VALUES ('business', 'test.created', 'system', 'test', 'smoke test')"
must_fail "append-only" "audit update" root firm_sna -e "UPDATE aud_event SET summary = 'changed'"
must_fail "append-only" "audit delete" root firm_sna -e "DELETE FROM aud_event"
[ "$(q "SELECT COUNT(*) > 0 FROM cfg_change_log")" = 1 ] || fail "config changes were not logged"
[ "$(q "SELECT COUNT(*) > 0 FROM cfg_status_transition WHERE workflow_code = 'matter'")" = 1 ] || fail "no matter workflow"

# ---------------------------------------------------------------------------
echo "== portal sample data (sample only, firm_sna)"
root firm_sna <<SQL
INSERT INTO cfg_practice_area (id, code, name) VALUES ($(id 161), 'lit', 'Litigation');
INSERT INTO cfg_matter_type (id, code, name) VALUES ($(id 162), 'civil_suit', 'Civil suit');
INSERT INTO iam_user (id, user_type, status, full_name, email) VALUES
  ($(id 1), 'staff',  'active', 'Sample Lawyer',       'lawyer@example.test'),
  ($(id 2), 'client', 'active', 'Sample Client Admin', 'admin@client.example.test');
INSERT INTO crm_client (id, client_no, legal_name, display_name, relationship_partner_id)
VALUES ($(id 10), 'CL-0001', 'Sample Client Ltd', 'Sample Client', $(id 1));
INSERT INTO ptl_membership (id, user_id, client_id, portal_role, matter_scope, status, approved_by, approved_at)
VALUES ($(id 20), $(id 2), $(id 10), 'client_admin', 'all', 'active', $(id 1), NOW(6));
INSERT INTO iam_session (id, user_id, token_hash, portal, idle_expires_at, absolute_expires_at)
VALUES ($(id 30), $(id 2), 'smoke-token-hash', 'client_portal', NOW(6) + INTERVAL 30 MINUTE, NOW(6) + INTERVAL 12 HOUR);
INSERT INTO mat_matter (id, matter_no, client_id, title, matter_type_id, practice_area_id, stage, priority, lead_user_id)
VALUES ($(id 40), 'MTR-2026-0001', $(id 10), 'Sample suit', $(id 162), $(id 161), 'active', 'medium', $(id 1));
INSERT INTO ptl_client_action (id, action_no, client_id, matter_id, action_type, title, status, requested_by, sent_at) VALUES
  ($(id 50), 'CA-2026-0001', $(id 10), $(id 40), 'acknowledge', 'Read the hearing note', 'sent', $(id 1), NOW(6)),
  ($(id 51), 'CA-2026-0002', $(id 10), $(id 40), 'upload', 'Send the trade licence', 'sent', $(id 1), NOW(6));
INSERT INTO ptl_action_recipient (action_id, user_id) VALUES ($(id 50), $(id 2)), ($(id 51), $(id 2));
INSERT INTO doc_requirement (matter_id, name, origin, status, client_action_id)
VALUES ($(id 40), 'Trade licence', 'staff', 'requested', $(id 51));
INSERT INTO ntf_notification (id, event_type, recipient_id, audience, channel, title, status, sent_at)
VALUES ($(id 80), 'action.requested', $(id 2), 'client', 'in_app', 'New request from your lawyer', 'sent', NOW(6));
SQL

# ---------------------------------------------------------------------------
echo "== roles and grants (firm_sna twice: the script must be idempotent)"
root -e "CREATE USER legalops_api IDENTIFIED BY 'api-check-pw';
         CREATE USER legalops_portal_api IDENTIFIED BY 'portal-check-pw';
         CREATE USER legalops_retention IDENTIFIED BY 'retention-check-pw';"
"$HERE/roles/apply.sh" grants sna "app=legalops_api,portal=legalops_portal_api,retention=legalops_retention"
"$HERE/roles/apply.sh" grants demo "app=legalops_api,portal=legalops_portal_api"
"$HERE/roles/apply.sh" grants sna "app=legalops_api,portal=legalops_portal_api,retention=legalops_retention"

# ---------------------------------------------------------------------------
echo "== portal role: only views and portal procedures"
CTX="SET ROLE 'firm_sna_portal'; USE firm_sna;
     SET @app_user_id = $(id 2), @app_client_id = $(id 10), @app_session_id = $(id 30), @app_request_id = 'smoke';"
portal() { as legalops_portal_api portal-check-pw -N -B -e "$CTX $1"; }

must_fail "denied" "login without SET ROLE" as legalops_portal_api portal-check-pw -e "SELECT 1 FROM firm_sna.ptl_v_my_matters"
expect 1 "my matters" portal "SELECT COUNT(*) FROM ptl_v_my_matters"
expect 2 "my actions" portal "SELECT COUNT(*) FROM ptl_v_actions"
expect 1 "acknowledge" portal "CALL ptl_mark_action_viewed($(id 50));
  CALL ptl_respond_action($(id 50), 'acknowledged', NULL, NULL, @r); SELECT @r IS NOT NULL"
expect "1	1" "upload + retry" portal "
  CALL ptl_submit_upload($(id 51), NULL, 'Trade licence', 'quarantine/smoke/1', 'ap-south-1', 'kms/firm_sna/v1',
                         'licence.pdf', 'application/pdf', 1024, REPEAT('ab', 32), NULL, @d1);
  CALL ptl_submit_upload($(id 51), NULL, 'Trade licence', 'quarantine/smoke/1', 'ap-south-1', 'kms/firm_sna/v1',
                         'licence.pdf', 'application/pdf', 1024, REPEAT('ab', 32), NULL, @d2);
  SELECT @d1 = @d2, (SELECT COUNT(*) FROM ptl_v_documents WHERE id = @d1)"
must_fail "(22023)" ".exe upload" portal "
  CALL ptl_submit_upload($(id 51), NULL, 'x', 'quarantine/smoke/2', 'ap-south-1', 'kms/firm_sna/v1',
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
  SELECT COUNT(*) FROM firm_sna.ptl_v_preferences WHERE event_type = 'action.requested' AND channel = 'in_app' AND enabled"
must_fail "(22023)" "notification channel" portal "CALL ptl_set_notification_preference('action.requested', 'sms', TRUE)"
COLLEAGUE="SELECT membership_id INTO @c FROM ptl_v_colleagues WHERE email = 'colleague@client.example.test';"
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
APP="SET ROLE 'firm_sna_app'; USE firm_sna; SET @app_user_id = $(id 1);"
app() { as legalops_api api-check-pw -N -B -e "$APP $1"; }
must_fail "denied" "login without SET ROLE" as legalops_api api-check-pw -e "SELECT 1 FROM firm_sna.mat_matter"
must_fail "denied" "app hard delete" app "SET @app_retention_run = 'on'; DELETE FROM mat_matter"
must_fail "denied" "app reads credentials" app "SELECT 1 FROM iam_credential LIMIT 1"
must_fail "denied" "app reads token hashes" app "SELECT token_hash FROM iam_session LIMIT 1"
expect 1 "app lists sessions" app "SELECT COUNT(*) FROM iam_session WHERE revoked_at IS NULL AND id = $(id 30)"
expect 1 "app sees the matter" app "SELECT COUNT(*) FROM mat_matter"
app "DELETE FROM ptl_action_recipient WHERE action_id = $(id 99)" || fail "app cannot undo a link"
must_fail "denied" "app runs maintenance" app "CALL sys_drop_expired_partition('kn_usage_event', 'p202401', $(id 70))"

# ---------------------------------------------------------------------------
echo "== definer and privilege hygiene"
for firm in firm_sna firm_demo; do
  bad="$(root -N -B -e "
    SELECT CONCAT('routine ', ROUTINE_NAME) FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = '$firm' AND DEFINER <> '${firm}_owner@%'
    UNION ALL SELECT CONCAT('view ', TABLE_NAME) FROM information_schema.VIEWS WHERE TABLE_SCHEMA = '$firm' AND DEFINER <> '${firm}_owner@%'
    UNION ALL SELECT CONCAT('trigger ', TRIGGER_NAME) FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA = '$firm' AND DEFINER <> '${firm}_owner@%'
    UNION ALL SELECT CONCAT('database grant to ', User) FROM mysql.db WHERE Db = '$firm' AND User <> '${firm}_owner'")"
  [ -z "$bad" ] || fail "$firm hygiene: $bad"
done

# ---------------------------------------------------------------------------
echo "== retention: drop an expired partition, never under legal hold"
root firm_sna <<SQL
INSERT INTO kn_usage_event (occurred_at, user_id, event_type) VALUES ('2024-01-15', $(id 1), 'search');
INSERT INTO legal_hold (id, scope_type, scope_id, reason, placed_by) VALUES ($(id 60), 'user', $(id 1), 'Sample hold', $(id 1));
INSERT INTO retention_run (id, record_type, cutoff, status) VALUES ($(id 70), 'kn_usage_event', NOW(6), 'approved');
SQL
RET="SET ROLE 'firm_sna_retention'; USE firm_sna; SET @app_retention_run = 'on';"
ret() { as legalops_retention retention-check-pw -N -B -e "$RET $1"; }
must_fail "legal hold" "drop under legal hold" ret "CALL sys_drop_expired_partition('kn_usage_event', 'p202401', $(id 70))"
must_fail "pmax"       "drop pmax"             ret "CALL sys_drop_expired_partition('kn_usage_event', 'pmax', $(id 70))"
must_fail "(55000)"    "drop a current month"  ret "CALL sys_drop_expired_partition('aud_event', CONCAT('p', DATE_FORMAT(CURRENT_DATE, '%Y%m')), $(id 70))"
ret "CALL sys_list_expired_partitions()" | grep -q "^kn_usage_event	p202401	" || fail "expired partition not listed"
root firm_sna -e "UPDATE legal_hold SET released_at = NOW(6), released_by = $(id 1), release_reason = 'Sample release' WHERE id = $(id 60)"
ret "CALL sys_drop_expired_partition('kn_usage_event', 'p202401', $(id 70))" || fail "expired partition was not dropped"
expect 0 "partition gone" q "SELECT COUNT(*) FROM information_schema.PARTITIONS WHERE TABLE_SCHEMA = 'firm_sna' AND TABLE_NAME = 'kn_usage_event' AND PARTITION_NAME = 'p202401'"
expect running "run marked running" q "SELECT status FROM retention_run WHERE id = $(id 70)"
expect 1 "drop audited" q "SELECT COUNT(*) FROM aud_event WHERE action = 'retention.partition_dropped'"

echo "OK: all DDL applied and smoke checks passed"
