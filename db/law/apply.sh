#!/usr/bin/env bash
# Create the shared law reference database (miaki_law), its roles and, optionally, grant them to logins.
#   db/law/apply.sh [reader=<user>,admin=<user>]     users must exist
# The admin client is $MYSQL (default: mysql). Safe to run again: an existing schema is left as it is.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
MYSQL="${MYSQL:-mysql}"
DB="${LAW_DB_NAME:-miaki_law}"
[[ "$DB" =~ ^[a-z][a-z0-9_]{1,62}$ ]] || { echo "bad database name" >&2; exit 2; }
has="$($MYSQL -N -B -e "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='$DB' AND TABLE_NAME='law_act'")"
if [ "$has" = 0 ]; then
  $MYSQL -e "CREATE DATABASE IF NOT EXISTS $DB CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci"
  $MYSQL "$DB" < "$here/00_law_reference.sql"
  echo "created $DB"
else
  last="$($MYSQL -N -B -e "SELECT COUNT(*) FROM information_schema.VIEWS WHERE TABLE_SCHEMA='$DB' AND TABLE_NAME='law_v_footnote'")"
  [ "$last" = 1 ] || { echo "$DB has only part of the schema: drop it and run this again" >&2; exit 1; }
  echo "$DB already has the schema"
fi
IFS=',' read -ra pairs <<<"${1:-}"
for p in "${pairs[@]:-}"; do
  [ -n "$p" ] || continue
  role="${p%%=*}"; user="${p#*=}"
  [[ "$role" =~ ^(reader|admin)$ && "$user" =~ ^[A-Za-z0-9_]{1,32}$ ]] || { echo "bad login: $p" >&2; exit 2; }
  other="$($MYSQL -N -B -e "SELECT COUNT(*) FROM mysql.role_edges WHERE TO_USER='$user' AND FROM_USER<>'miaki_law_$role'")"
  [ "$other" = 0 ] || { echo "login $user already holds another role" >&2; exit 2; }
  $MYSQL -e "GRANT 'miaki_law_$role' TO '$user'@'%'; SET DEFAULT ROLE NONE TO '$user'@'%';"
done
