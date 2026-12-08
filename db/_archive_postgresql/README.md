# Database (PostgreSQL 18)

Design and rationale: [docs/database/DATABASE_DESIGN.md](../docs/database/DATABASE_DESIGN.md).

```
db/
├── control/00_control_plane.sql   Miaki control plane (own database). No firm content, ever.
├── firm/                          Applied, in order, to EVERY firm schema (firm_<code>)
│   ├── 00_platform.sql            kernel: helpers, counters, partitions, outbox, links, notes, checklists
│   ├── 01_iam.sql                 users, sessions, MFA, invites, roles, four-eyes approvals
│   ├── 02_config.sql              firm profile, settings, code lists, workflows, templates, alerts, retention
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
│   ├── 13_access.sql              ethical walls (acl_grant), matter scope function, portal views
│   ├── 14_reporting.sql           derived-state views, portfolio, SLA, orphan check
│   ├── 15_portal_api.sql          client portal: session checks, read views, SECURITY DEFINER write functions
│   ├── 16_maintenance.sql         guarded drop of expired monthly partitions (retention role only)
│   ├── 20_seed_starter_pack.sql   sample configuration for a new firm (never data)
│   └── 90_optional_cross_module_fks.sql   optional guards while modules share one schema
├── roles/firm_roles.sql           per-firm roles and grants; idempotent, re-run after every migration
└── validate.sh                    applies everything to a throwaway postgres:18 container and runs the smoke tests
```

## Apply to a new firm

```sql
CREATE EXTENSION IF NOT EXISTS pg_trgm;          -- once per database
CREATE SCHEMA firm_acme;
SET search_path TO firm_acme, public;
\i db/firm/00_platform.sql
-- … every numbered file in order …
SELECT sys_ensure_month_partitions('aud_event', current_date, 3);   -- and the other partitioned tables
```

Then, as a database admin (after every migration):

```bash
psql -d legalops_cell -v firm=firm_acme \
     -v logins='app=legalops_api,portal=legalops_portal_api,auth=legalops_auth' \
     -f db/roles/firm_roles.sql
```

On managed PostgreSQL the admin is not a superuser: it needs CREATEROLE and SET on the roles it creates
(`createrole_self_grant = 'set, inherit'`) to change ownership and default privileges.

In production a migration tool (Flyway, Sqitch or Atlas) runs the same files per tenant schema and
records progress in `ctl.tenant_migration`.

## Validate

```bash
bash db/validate.sh      # needs Docker running
```

It applies the control plane and two firm schemas, runs the role script three times (it must be idempotent), then checks:
hard delete blocked, audit append-only, portal role limited to its views and functions (respond, upload + retry, bad file type,
message, invite, stale session refused), app role cannot delete or read secrets, every object owned by the owner role,
every SECURITY DEFINER function pins a `pg_temp`-last search_path, PUBLIC executes nothing, and an expired partition is
dropped only after its legal hold is released. Last run: clean on postgres:18, 7 Dec 2026.
