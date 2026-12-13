# Database (MySQL 8.4 LTS)

Design and rationale: [docs/database/DATABASE_DESIGN.md](../docs/database/DATABASE_DESIGN.md).
The earlier PostgreSQL 18 version is kept for reference in `_archive_postgresql/`. It is not applied anywhere.

```
db/
├── control/
│   ├── 00_control_plane.sql       Miaki control plane (database miaki_control). No firm content, ever.
│   ├── 10_seed_plans.sql          Sample plans, plan modules and add-ons; safe to re-run
│   └── upgrade_01_staff_password.sql  One-off ALTER for a control DB made before console password sign-in
├── firm/                          Applied, in order, to EVERY firm database (firm_<code>) by its owner account
│   ├── 00_platform.sql            kernel: delete guard, UUIDv7, counters, monthly partitions, outbox, links, notes, checklists
│   ├── 01_iam.sql                 users, sessions, MFA, invites, roles, four-eyes approvals
│   ├── 02_config.sql              firm profile, settings, code lists, workflows, templates, alerts, retention, config change log
│   ├── 03_crm.sql                 clients, contacts, related entities, interactions, opportunities
│   ├── 04_intake.sql              4-step intake (screenshots / pasted text, suggestions, team)
│   ├── 05_matter.sql              matters, status history, parties, team history, key dates
│   ├── 06_task_calendar.sql       tasks, dependencies, events / hearings, availability
│   ├── 07_document.sql            documents, versions, evidence, requirements, reviews, access log
│   ├── 08_ai.sql                  AI jobs, assessments + versions, suggestions, similar matters, recommendations
│   ├── 09_knowledge_capacity.sql  knowledge items + usage; skills profile + workload snapshots
│   ├── 10_portal_comms.sql        portal membership, client actions, client updates, messages
│   ├── 11_compliance.sql          obligations, reminders, escalations
│   ├── 12_notify_audit.sql        notifications, business audit (partitioned, append-only)
│   ├── 13_access.sql              ethical walls (acl_grant), visible-matter view, portal read views
│   ├── 14_reporting.sql           derived-state views, portfolio, SLA, orphan check
│   ├── 15_portal_api.sql          client portal: session checks, read views, write procedures
│   ├── 16_maintenance.sql         guarded drop of expired monthly partitions (retention role only)
│   ├── 20_seed_starter_pack.sql   sample configuration for a new firm (never data); safe to re-run
│   ├── upgrade/02_permissions.sql   One-off for firm DBs made before iam_permission: run, then 20_seed, then run again
│   └── optional/90_optional_cross_module_fks.sql   optional guards (not in the default apply loop)
├── roles/
│   ├── apply.sh                   bootstrap | grants | unlock-owner | lock-owner | control-grants  (run as a MySQL admin)
│   ├── control_grants.sql         prints: miaki_control roles (miaki_router, miaki_console_app) and grants
│   ├── firm_bootstrap.sql         prints: CREATE DATABASE, locked owner account, its grant
│   └── firm_grants.sql            prints: per-firm roles and every grant; re-run after every migration
└── validate.sh                    applies everything to a throwaway mysql:8.4 container and runs the smoke tests
```

## Server settings (required)

```ini
default_time_zone               = '+00:00'   # every DATETIME is UTC
log_bin_trust_function_creators = 1          # the owner account creates functions and triggers
activate_all_roles_on_login     = OFF        # services must SET ROLE explicitly
character_set_server            = utf8mb4
collation_server                = utf8mb4_0900_ai_ci
```

Always connect with `--default-character-set=utf8mb4` (every file also starts with `SET NAMES utf8mb4`).

## Apply to a new firm

```bash
export MYSQL="mysql --login-path=cell_admin"                 # a MySQL admin on the firm's cell
db/roles/apply.sh bootstrap acme                              # firm_acme + locked firm_acme_owner

FIRM_OWNER_PASSWORD="$(secret get …)" db/roles/apply.sh unlock-owner acme
for f in db/firm/[0-9]*.sql; do
  mysql --default-character-set=utf8mb4 -u firm_acme_owner -p firm_acme < "$f"
done
mysql -u firm_acme_owner -p firm_acme -e "CALL sys_ensure_month_partitions('aud_event', CURRENT_DATE, 3)"  # and the other logs
db/roles/apply.sh lock-owner acme

db/roles/apply.sh grants acme "app=acme_api,portal=acme_portal_api,report=acme_report,retention=acme_retention,auth=acme_auth"
```

Each login holds exactly one role of one firm; `apply.sh` refuses a login that already holds another,
because `SET ROLE ALL` would otherwise reach the other firm.

The server needs its time zone tables (`mysql_tzinfo_to_sql /usr/share/zoneinfo | mysql -u root mysql`):
`sys_firm_today()` works out "today" in the firm's time zone for due dates and ages, and fails loudly without them.

The owner account is the DEFINER of every view, routine and trigger, and stays locked between migrations.
DDL in MySQL is not transactional. Write migrations as expand → backfill → contract, so each step can be
re-run safely. In production a migration tool (Flyway, Liquibase or Atlas) runs the same files per firm
database and records progress in `miaki_control.tenant_migration`.

## Each request from a service

```sql
SET ROLE 'firm_acme_app';                  -- or _portal, _report, _retention, _auth
USE firm_acme;
SET @app_user_id = UUID_TO_BIN(?), @app_request_id = ?;
-- portal: also @app_client_id, @app_session_id and @app_session_token_hash (SHA-256 hex of the cookie)
-- matter status change: also @app_change_reason (written to mat_status_history)
```

The connection pool must run `RESET CONNECTION` before reusing a connection, so roles and `@app_*` variables
never leak between requests.

## Validate

```bash
bash db/validate.sh      # needs Docker running; takes under a minute
```

It checks the following:

- **Setup:**
  - Applies the control plane, then bootstraps two firm databases as their owner accounts.
  - Re-runs the seed and checks it changed nothing.
  - Locks the owners, then runs the grant script three times to prove it is idempotent.
- **Basic rules:**
  - Hard delete is blocked.
  - The audit log is append-only.
- **Portal role, as a real login with `SET ROLE`:**
  - Flows: respond, upload with retry, `.exe` refused, message, request a call, read receipts, notifications,
    profile, preferences, invite / re-scope / remove a colleague.
  - No table access, no internal routines and no other firm.
  - A stale session is refused.
  - Uploads stay internal, and an invited colleague waits for firm approval.
  - Every portal write is audited and raises an outbox event.
- **App role:** it cannot hard-delete (even with `@app_retention_run = 'on'`), read credentials or session token
  hashes, or run maintenance.
- **Logins:** a login that skips `SET ROLE` has no access.
- **Definers:** every view, routine and trigger has the firm owner as DEFINER.
- **Retention:** an expired partition is dropped only after its legal hold is released. pmax and current months
  are never dropped.

Last run: clean on mysql:8.4 (8.4.13), 7 Dec 2026.
