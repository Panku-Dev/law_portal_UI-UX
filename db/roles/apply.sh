#!/usr/bin/env bash
# =============================================================================
# Per-firm database admin (MySQL 8.4). Run as a MySQL admin.
#
#   db/roles/apply.sh bootstrap    <code>             create firm_<code> + its locked owner
#   db/roles/apply.sh grants       <code> [logins]    (re)create roles and grants
#   db/roles/apply.sh unlock-owner <code>             before migrations; password from
#                                                     $FIRM_OWNER_PASSWORD (secret manager)
#   db/roles/apply.sh lock-owner   <code>             right after migrations
#
#   logins: comma list role=user, e.g. app=sna_api,portal=sna_portal_api
#           (users must exist; they get the role with no default role).
#           Each login holds exactly one role of one firm: apply.sh refuses a login
#           that already holds any other role, so SET ROLE ALL cannot cross firms.
#
# The admin client is $MYSQL (default: mysql, using ~/.my.cnf or a login path).
# Example against the dev container:
#   MYSQL="docker exec -i legalops-my-dev mysql -uroot -p..." db/roles/apply.sh grants sna
# All commands are idempotent.
# =============================================================================
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
MYSQL="${MYSQL:-mysql}"

usage() { sed -n '4,14p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
[ $# -ge 2 ] || usage
cmd="$1"; code="$2"; logins="${3:-}"
[[ "$code" =~ ^[a-z][a-z0-9_]{1,30}$ ]] || { echo "firm code must match ^[a-z][a-z0-9_]{1,30}\$" >&2; exit 2; }
firm="firm_${code}"

# Print statements from a generator file, then run them.
run_generated() {
  local gen="$1" out
  out="$( { printf "SET @firm = '%s';\n" "$firm"; cat "$gen"; } | $MYSQL -N -B --raw 2>&1 | grep -v 'Using a password' || true)"
  if [ -z "$out" ]; then echo "nothing generated: does database $firm exist?" >&2; exit 1; fi
  if grep -q '^ERROR' <<<"$out"; then echo "$out" >&2; exit 1; fi
  printf '%s\n' "$out" | $MYSQL 2>&1 | { grep -v 'Using a password' || true; } | { if grep .; then exit 1; fi; }
}

case "$cmd" in
  bootstrap)
    run_generated "$here/firm_bootstrap.sql"
    echo "bootstrapped $firm (owner ${firm}_owner is locked)"
    ;;
  grants)
    run_generated "$here/firm_grants.sql"
    if [ -n "$logins" ]; then
      sql=""
      IFS=',' read -ra pairs <<<"$logins"
      for p in "${pairs[@]}"; do
        role="${p%%=*}"; user="${p#*=}"
        [[ "$role" =~ ^(app|portal|report|retention|auth)$ ]] || { echo "unknown role in logins: $role" >&2; exit 2; }
        [[ "$user" =~ ^[A-Za-z0-9_]{1,32}$ ]] || { echo "bad login name: $user" >&2; exit 2; }
        # One login = one role of one firm. A login holding a second role (another firm's, or
        # another role of this firm) could widen itself with SET ROLE ALL, so refuse it.
        other="$($MYSQL -N -B -e "SELECT GROUP_CONCAT(FROM_USER) FROM mysql.role_edges
                 WHERE TO_USER = '${user}' AND FROM_USER <> '${firm}_${role}'" 2>&1 | grep -v 'Using a password' || true)"
        if [ -n "$other" ] && [ "$other" != "NULL" ]; then
          echo "login $user already holds $other; give each firm role its own login" >&2; exit 2
        fi
        sql+="GRANT '${firm}_${role}' TO '${user}'@'%'; SET DEFAULT ROLE NONE TO '${user}'@'%';"$'\n'
      done
      printf '%s' "$sql" | $MYSQL 2>&1 | { grep -v 'Using a password' || true; } | { if grep .; then exit 1; fi; }
    fi
    echo "roles and grants applied for $firm"
    ;;
  unlock-owner)
    : "${FIRM_OWNER_PASSWORD:?set FIRM_OWNER_PASSWORD from the secret manager}"
    pw="$(printf '%s' "$FIRM_OWNER_PASSWORD" | sed -e 's/\\/\\\\/g' -e "s/'/''/g")"   # SQL string literal
    printf "ALTER USER '%s_owner'@'%%' IDENTIFIED BY '%s' ACCOUNT UNLOCK;\n" "$firm" "$pw" \
      | $MYSQL 2>&1 | { grep -v 'Using a password' || true; } | { if grep .; then exit 1; fi; }
    echo "${firm}_owner unlocked: run the migrations, then lock-owner"
    ;;
  lock-owner)
    printf "ALTER USER '%s_owner'@'%%' ACCOUNT LOCK;\n" "$firm" \
      | $MYSQL 2>&1 | { grep -v 'Using a password' || true; } | { if grep .; then exit 1; fi; }
    echo "${firm}_owner locked"
    ;;
  *) usage ;;
esac
