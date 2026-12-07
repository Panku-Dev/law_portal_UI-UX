# Legal Ops Platform — Database Design (v0.2, MySQL, 7 Dec 2026)

Audience: database developers, DBAs, solution architects and the product manager.
DDL: [`db/`](../../db/README.md). Status: **proposal for review**. All DDL, the role scripts and the smoke tests run clean on MySQL 8.4 LTS
(`db/validate.sh`, 7 Dec 2026). The engine changed from PostgreSQL 18 to MySQL on 7 Dec 2026 (ADR-05, §13); the PostgreSQL version is kept in
`db/_archive_postgresql/` for reference only.

**Sources, newest wins:** DESIGN_GUIDE.md and SCREENS.md (Dec 2026 decisions), then SRS v1.0, FAQ v1.0, BRD v1.0.
Where a Dec 2026 decision changed the SRS (4-step intake, no WhatsApp/mailbox connection, Lead/Support roles,
Completed → Closed, Miaki console), this design follows the decision and says so.

---

## 1. Summary

| Question | Answer |
|---|---|
| Engine | **MySQL 8.4 LTS**, InnoDB, `utf8mb4_0900_ai_ci`, UTC (relational, as FAQ Q163 recommends). Vitess only if one firm ever outgrows a cluster. |
| Tenancy | **One database per law firm** (`firm_<code>`; in MySQL a database is a schema), matching the vendor decision “own database schema, storage, encryption key and data region”. |
| Vendor data | A **separate control-plane database** for Miaki. It never holds firm content, by construction. |
| Shard key | The **firm** (database). Placement lives in `miaki_control.tenant_placement` (the shard map). |
| Scale-out path | Shared cluster per region → more clusters (cells) in the region, firms placed and moved whole → dedicated cluster for big firms. No schema change on the way. |
| Inside a firm | Monthly range partitions on high-volume, time-ordered tables (audit, notifications, access logs, outbox, logins, knowledge usage). |
| Loose coupling | 13 modules by table prefix. Hard FKs only inside a module; cross-module references are soft (BINARY(16) id + index + orphan check). Modules talk through an outbox. Unlocked rules live in configuration and `attrs JSON`, not in columns. |
| Sizes | Per firm database: 100 tables, 23 views, 8 functions, 22 procedures. Control plane: 33 tables. |

## 2. What the database must guarantee (non-negotiables)

These are fixed even while the client’s requirements are not locked:

1. **Firm isolation.** No query path from one firm’s data to another’s; Miaki cannot read firm content (§7.5).
2. **Deny by default.** Every read path filters by role + scope + ethical wall (SRS §3.2, SEC-AUTH-003/005/010).
3. **No hard delete** of business records; archive with reason (FR-024). Retention runs are approved and audited.
4. **Append-only audit** (FR-118) and an immutable matter timeline.
5. **AI output kept separate** from human/approved text (FR-036, DATA-008); AI drafts are always Internal.
6. **Client sees only approved, client-visible content** (FR-070, DATA-010), with one of three visibilities: Internal, Client visible, Restricted.
7. **Originals kept unchanged** for intake sources and files (FR-009, DATA-007).
8. **UTC storage, Asia/Dhaka display** (DATA-004, NFR-009); Unicode throughout (Bangla text, FAQ Q138).

## 3. Architecture

```mermaid
flowchart LR
  subgraph Edge
    R[Router / API gateway<br/>host → firm_id]
  end
  subgraph CP[Miaki control plane · own DB]
    C1[(miaki_control: firms, placement,<br/>plans, billing, support,<br/>status, staff, audit)]
  end
  subgraph Cell1[Region cell · e.g. Dhaka]
    A1[App API + workers] --> P1[(MySQL cluster<br/>firm_a · firm_b · …)]
    A1 --> O1[(Object storage<br/>bucket per firm, KMS key per firm)]
    A1 --> S1[(Search index<br/>per-firm index)]
  end
  subgraph Cell2[Dedicated cell · enterprise firm]
    A2[App API + workers] --> P2[(MySQL cluster<br/>firm_x)]
  end
  R -- placement lookup (cached) --> C1
  R --> A1
  R --> A2
  A1 -. usage totals only .-> C1
  A2 -. usage totals only .-> C1
```

- **Control plane** (Miaki): tenant directory, plans, billing, support, platform status. Reachable by the console.
- **Cells** (per region, data residency, FAQ Q158 still OPEN): app + MySQL cluster (primary + replicas) + object storage + search for many firms.
- **Firm database**: everything a firm owns. Workspace and client portal use the same database (FAQ Q91), through different DB roles.
- Data flows from cells to the control plane **only** as aggregates (seats, storage bytes, AI credits) and opt-in support diagnostics.

## 4. Tenancy, sharding and partitioning

### 4.1 Three axes of “sharding”

| Axis | How | When |
|---|---|---|
| **Horizontal by tenant** | Database per firm. Router reads `tenant_placement` → cluster (cell) and database. | Day one. |
| **Scale-out of tenants** | Add clusters to the region, place new firms there, and move a firm whole (§9.5) to rebalance. The placement table is the shard map, so the app never changes. Vitess is the option if a single firm ever has to span clusters. | When one regional cluster is full (likely > ~200 firms or > ~2 TB). |
| **Vertical by module** | Prefix-per-module + soft references + outbox let a module (e.g. audit, notifications, AI jobs) move to its own database later. | Only if a module’s load profile diverges (e.g. AI job volume). |
| **Time inside a tenant** | Monthly `RANGE COLUMNS` partitions on append-heavy tables; seal + export + `DROP PARTITION` for retention. | Day one for the listed tables. |

### 4.2 Why the firm is the shard key (ADR-01)

- Every query in the product is scoped to one firm; nothing joins across firms. Miaki is **forbidden** to see cross-firm
  content, so cross-tenant queries are a non-goal, not a cost.
- Database-per-firm gives physical separation, per-firm backup/restore (MySQL Shell `util.dumpSchemas(["firm_x"])` or
  `mysqldump --single-transaction --routines --triggers firm_x`), per-firm migration pacing, per-firm DB roles, and clean offboarding
  (`DROP DATABASE` + destroy the firm key).
- A MySQL cluster holds hundreds of databases comfortably (about 150 objects per firm; size `table_open_cache` and
  `table_definition_cache` for it). A legal-ops market needs tens to low hundreds of firms per region.
- **Trade-off accepted:** no `firm_id` column on every row. Reversal cost (move to a pooled row-based model): add
  `firm_id` to every table and PK, ~2–3 sprints. Revisit only if we sell to thousands of very small firms (ADR-01 review trigger).

### 4.3 Can one firm outgrow one node?

Assumed sizing for an SN&A-sized firm (to confirm in TD-11): 100 staff, 2 000 matters/year, 60 000 documents/year
(metadata only; files are in object storage), ~5 M audit rows/year, ~3 M notifications/year.
That is a few GB per year of row data: one node is enough for many years. Escape hatches, in order:
partitioning + cold archive → read replica for reports → dedicated cluster → move audit/notification modules to their own database.

### 4.4 Partitioned tables

| Table | Key | Grain | Retention action |
|---|---|---|---|
| `aud_event` | `occurred_at` | month | seal digest → export Parquet to cold storage → drop (policy, e.g. 7 y) |
| `ntf_notification` | `created_at` | month | drop after policy (e.g. 13 months) |
| `doc_access_log` | `occurred_at` | month | follows audit policy |
| `iam_login_event` | `occurred_at` | month | drop after policy |
| `kn_usage_event` | `occurred_at` | month | drop after policy |
| `sys_outbox` | `created_at` | month | drop 1 month after published |
| `miaki_control.audit_event` | `occurred_at` | month | Miaki policy |

Rules (MySQL partitioning limits): the PK is `(id, time)` because every unique key must contain the partition column; a
partitioned table has **no foreign keys** in or out and no FULLTEXT index. Each ends in a `pmax` partition (`LESS THAN (MAXVALUE)`);
`sys_ensure_month_partitions(table, from, months)` splits `pmax` with `REORGANIZE PARTITION` to stay 3 months ahead (alert if `pmax`
holds rows). Partitions are named `pYYYYMM`.
Candidates later: `msg_message`, `ai_job`, `cap_workload_snapshot` (yearly).

## 5. Conventions (how to read and extend the schema)

### 5.1 Columns every business table has
`id BINARY(16)` · `created_at/created_by` · `updated_at` (kept by `ON UPDATE CURRENT_TIMESTAMP(6)`) and `updated_by` · `row_version`
(optimistic locking, NFR-019: the app writes `SET …, row_version = row_version + 1 WHERE id = ? AND row_version = ?` and treats 0 rows
as a conflict) · `archived_at/archived_by/archive_reason` (FR-024) · where relevant `legal_hold`, `retention_until`, `attrs JSON`.
Every time is `DATETIME(6)` in UTC (server `default_time_zone = '+00:00'`).
Triggers: `<table>_no_delete` calls `sys_forbid_delete` (hard delete blocked unless an approved retention run sets `@app_retention_run`);
append-only tables have `<table>_no_update` / `_no_delete` calling `sys_append_only`.

**Patterns MySQL needs** (used throughout the DDL):
- *Partial unique index* (e.g. one active Lead per matter): a `VIRTUAL` column that is `1` when the rule applies and `NULL`
  otherwise, included in the `UNIQUE` key; NULLs never collide.
- *Arrays*: `JSON` arrays checked with `JSON_TYPE(col) = 'ARRAY'`; filtered ones get a multi-valued index
  `((CAST(col AS CHAR(100) ARRAY)))` and are queried with `MEMBER OF`. MySQL 8.4 refuses a column default on such a column
  (error 3903), so tag columns are nullable: NULL means no tags.
- *Text search*: InnoDB `FULLTEXT` indexes on clients, intake, matters, parties, documents and knowledge.
  Fuzzy duplicate warnings move to the search service; there is no trigram index.
- *Null-safe comparison*: `NOT (a <=> b)` replaces `IS DISTINCT FROM`.

### 5.2 Identifiers
- UUID v7 stored as `BINARY(16)`: time-ordered (good InnoDB clustered-index locality), globally unique (safe across shards, imports and
  merges), no AUTO_INCREMENT to coordinate. The application generates v7 and converts at the edge with `UUID_TO_BIN(?)` /
  `BIN_TO_UUID(col)`, without the swap flag (v7 is already ordered). SQL-only inserts (the seed) fall back to the column default
  `UUID_TO_BIN(UUID(), 1)`; procedures use `sys_uuid_v7()`.
- Display numbers (`MTR-2026-0142`, `INT-2026-0388`, `CL-0412`, `CA-…`, `OB-…`, `KN-…`) from `sys_next_ref(scope, period, width)`, per
  firm (an upsert on `sys_counter`, safe under concurrency).
  They are labels, never join keys (DATA-001). Legacy ids go in `legacy_refs` (FAQ Q136).

### 5.3 Loose coupling rules (ADR-04)
1. **Module = table prefix**: `iam_ cfg_ tpl_ crm_ int_ mat_ tsk_ cal_ doc_ ai_ kn_ cap_ ptl_ msg_ cmp_ ntf_ aud_ acl_ sys_`.
2. **Hard FK inside a module only.** Cross-module references are BINARY(16) columns commented `-- → table (soft)`, indexed,
   validated by the API, and checked nightly by `sys_orphan_check`. Optional guard FKs: `optional/90_optional_cross_module_fks.sql`.
3. **Polymorphic context** (`context_type`, `context_id`) for things that attach to many owners: tasks, documents, notes,
   checklist items, events, AI jobs. Allowed types are a registry in code: `matter, client, intake, obligation, event, document, client_action`.
4. **Generic link table** `record_link` for many-to-many relations that requirements keep adding
   (knowledge ↔ matter, duplicate flags, “used as reference”).
5. **Outbox** `sys_outbox`: a module never calls another module’s tables to react; it publishes `matter.status_changed`,
   `document.visibility_changed`, … and consumers (notifications, search, reporting, metering) subscribe. Payloads are versioned.
6. **Denormalise for scope, not for display**: `matter_id`/`client_id` are copied onto documents, notes, events and audit rows so
   ACL and timelines need no cross-module join.

### 5.4 Configuration over schema (what to do when a requirement changes)

| Change the client asks for | Where it goes | Migration? |
|---|---|---|
| New status, rename a status, new allowed transition | `cfg_code` + `cfg_status_transition` (`semantic` keeps reports stable) | No |
| New matter type / practice area / mandatory field for an area | `cfg_matter_type`, `cfg_practice_area`, `cfg_field_def`, `cfg_field_rule` | No |
| New custom field on matter / client / obligation | `cfg_field_def` + entity `attrs JSON` (add a generated column + index if filtered) | No |
| New document type and its default visibility | `cfg_code` list `document_type`, `attrs.default_visibility` | No |
| New reminder offsets, escalation targets | `cfg_alert_rule` | No |
| Capacity weights / thresholds, readiness weights | `cfg_setting` namespaces `capacity`, `readiness` | No |
| New intake source (e.g. WhatsApp Business API later, FR-116) | new `source_kind` value + `sys_integration` row | One CHECK change |
| A custom field becomes core and heavily filtered | promote from `attrs` to a column (expand → backfill → contract) | Yes, online |

Rule of thumb: values that **drive code behaviour** are `CHECK`-constrained `VARCHAR` (a change drops and re-adds the CHECK, which
re-checks existing rows); values that are **firm vocabulary** are `cfg_code`. No MySQL `ENUM` columns (changing them can rebuild the table,
and they sort by position). Every config change is captured in `cfg_change_log` by generated `AFTER INSERT/UPDATE/DELETE` triggers on the
17 configuration tables (FR-121).

## 6. Module catalogue

### 6.1 Entity map (core)

```mermaid
erDiagram
  crm_client ||--o{ crm_contact : has
  crm_client ||--o{ crm_interaction : logs
  crm_client ||..o{ mat_matter : "soft"
  crm_client ||..o{ cmp_obligation : "soft"
  int_request ||--o{ int_source : captures
  int_request ||--o{ int_team_member : proposes
  int_request ||..o| mat_matter : "converts to"
  mat_matter ||--o{ mat_team_member : "team history"
  mat_matter ||--o{ mat_status_history : transitions
  mat_matter ||--o{ mat_party : parties
  mat_matter ||..o{ tsk_task : "soft"
  mat_matter ||..o{ cal_event : "soft"
  mat_matter ||..o{ doc_document : "soft (context)"
  doc_document ||--o{ doc_version : versions
  doc_document ||--o{ doc_evidence : "evidence"
  mat_matter ||..o{ doc_requirement : "expected docs"
  mat_matter ||..o{ ai_assessment : "3 formats"
  ai_assessment ||--o{ ai_assessment_version : versions
  ai_job ||--o{ ai_job_source : reads
  mat_matter ||..o{ ptl_client_update : "soft"
  mat_matter ||..o{ ptl_client_action : "soft"
  ptl_membership ||--o{ ptl_matter_access : grants
  mat_matter ||..o{ kn_item : "archived as"
  mat_matter ||..o{ aud_event : timeline
```

Solid lines are hard FKs (same module); dotted lines are soft references.

### 6.2 Tables by module

**Platform kernel (00):** `sys_counter`, `sys_outbox`*, `sys_idempotency`, `record_link`, `note`, `chk_item`; routines `sys_forbid_delete`,
`sys_append_only`, `sys_uuid_v7`, `sys_next_ref`, `sys_ensure_month_partitions`.
`note` covers matter internal notes (scopes: matter team, lead and partners, partner only, me only) and client relationship notes;
a CHECK forbids an internal note from being client visible. `chk_item` covers closing, hearing-prep, obligation and client-action checklists.

**Identity & RBAC (01):** `iam_user` (staff, client, external, auditor — one table, SRS “User.type”), `iam_credential`, `iam_mfa_factor`,
`iam_backup_code`, `iam_session`, `iam_login_event`*, `iam_invite` (7 days, single use), `iam_role`, `iam_role_permission` (scope:
none / own / assigned / client_owned / practice_area / firm), `iam_user_role`, `user_preference`, `wf_approval_request` (four-eyes, CHECK
requester ≠ decider).

**Configuration (02):** `firm_profile` (white-label singleton: name, tagline, motto, values, accent, timezone, region), `cfg_setting`,
`cfg_code`, `cfg_practice_area`, `cfg_matter_type`, `cfg_practice_area_matter_type`, `cfg_field_def`, `cfg_field_rule`, `cfg_status_transition`,
`tpl_template` + `tpl_template_version` (only approved versions used), `cfg_alert_rule`, `cfg_retention_policy`, `legal_hold`, `retention_run`,
`saved_view`, `kpi_definition`, `sys_integration` (secrets by reference only), `data_export_request`, `cfg_change_log`.

**CRM / Client 360° (03):** `crm_client` (stable `client_no`, relationship partner, FULLTEXT for search and duplicate warning), `crm_client_relation`,
`crm_contact` (removal = Inactive; same person at two organisations = two contacts sharing `user_id`), `crm_interaction` (+ participants;
visibility Team / Partner only / Client visible), `crm_opportunity` (follow-up needs owner and due date; dismiss needs reason).

**Intake (04)** — Dec 2026 four steps: `int_request` (multi-select `source_types` JSON array, rich-text request, `draft JSON` for the evolving draft
fields, current step, convert / reject), `int_source` (original kept unchanged by trigger; extracted text editable), `int_issue_item`
(issues and laws, ticked by default), `int_required_doc` (checklist matched to uploads; missing items become `doc_requirement` on the matter),
`int_team_member` (Lead / Support, AI-suggested or added by user, one Lead). Suggested fields with confidence → `field_suggestion`;
similar matters → `ai_similar_result`; duplicates → `record_link` (never merged).

**Matter (05):** `mat_matter` (stage: intake → assessment → preparation → active → completed → closed, or cancelled; `sub_status`:
awaiting client / hearing scheduled / on hold; `confidentiality` standard / restricted; denormalised `lead_user_id`; readiness score
**with breakdown**), `mat_status_history` (append-only, reason required), `mat_party`, `mat_team_member` (periods + reason + source;
virtual-column unique key = exactly one active Lead), `mat_key_date`.

**Tasks & calendar (06):** `tsk_task` (never deleted: cancel needs reason; `visibility` client_visible only through a client action), `tsk_dependency`,
`cal_event` (hearing, deadline, meeting, compliance, internal; court info; client visible shows date/time/place only), `cal_event_participant`,
`cal_event_change` (reschedule/cancel/outcome history, append-only), `cal_availability` (leave, HR sync).

**Documents (07):** `doc_document` (context, visibility ∈ {internal, client_visible, restricted}, status per DESIGN_GUIDE §5.1, CHECK: AI drafts
always Internal; quarantined never client visible; `acl_version` drives re-index), `doc_version` (storage ref, region, key ref, original
filename, checksum, scan status — never overwritten), `doc_evidence`, `doc_requirement` (Missing / Requested / Received / Under review /
Verified / Revision / Waived), `doc_review`, `doc_visibility_change` (reason + suitability check), `doc_access_log`*.

**AI (08):** `ai_job` (all async work: extraction, OCR, transcription, assessment, recommendations; model/provider/version, credits,
idempotency key, clarification payload), `ai_job_source` (restricted sources counted, not named), `ai_assessment` (one per matter and format:
internal brief, court draft, client summary), `ai_assessment_version` (`ai_content` and `human_content` stored apart; sources, instructions,
reviewer, approval), `field_suggestion` (DATA-008), `ai_similar_result` (firm archive or licensed external source; similarity is a signal),
`ai_recommendation` (team / rebalance; decision required, AI never assigns), `ai_feedback`.

**Knowledge & capacity (09):** `kn_item` (submitted → in review → approved / returned; index status; ACL version), `kn_item_document`,
`kn_usage_event`*; `cap_profile` (skills, seniority, courts — never a rating), `cap_profile_practice_area`, `cap_workload_snapshot` (daily, for trends).

**Client portal & communication (10):** `ptl_membership` (client admin / client user, firm approval, matter scope all/selected),
`ptl_matter_access`, `ptl_client_action` (upload / acknowledge / approve / answer; SRS §6.2 states; Overdue derived), `ptl_action_recipient`,
`ptl_action_response` (append-only; records the version seen), `ptl_client_update` (AI draft, lawyer body and **frozen approved body** apart;
channels portal/email only), `ptl_update_delivery`, `msg_thread`, `msg_participant`, `msg_message`, `msg_receipt`.
Communication log = view `comm_v_log` over interactions, updates and messages (no fourth copy).

**Compliance (11):** `cmp_obligation` (type, authority, due/expiry, RRULE recurrence, owner, risk; completion needs evidence; recurrence chain
with one next cycle), `cmp_reminder` (from alert-rule offsets), `cmp_escalation`.

**Notifications & audit (12):** `ntf_notification`* (trigger, recipient, channel, status, read/ack — critical stays until acknowledged),
`ntf_preference`, `aud_event`* (single business audit + matter timeline; milestones flagged), `aud_partition_seal` (tamper evidence;
`partition_name` = `'<table>.<partition>'`).

**Access (13):** `acl_grant` (explicit allow/deny per matter/document/client/knowledge item; time-bound; deny wins),
view `acl_v_visible_matter (user_id, matter_id)` and function `acl_can_see_matter(user, matter)`, portal session functions
`ptl_i_session_user()` / `ptl_i_session_membership()`, portal views `ptl_v_my_matters`, `ptl_v_documents`, `ptl_v_updates`,
`ptl_v_actions`, `ptl_v_events`, and `comm_v_log`.

**Reporting (14):** derived-state views (`rpt_v_client_action_state`, `rpt_v_obligation_state`, `rpt_v_task_state`), `rpt_v_matter_portfolio`,
`rpt_v_intake_sla`, `sys_orphan_check`.

\* partitioned monthly.

**Control plane (`db/control`, database `miaki_control`):** `firm`, `firm_status_history`, `firm_contact`, `firm_setup_flag`, `db_cluster`, `tenant_placement`
(region immutable by trigger), `tenant_migration`, `plan`, `plan_module`, `addon`, `subscription` (one active per firm), `firm_module`, `usage_daily`,
`invoice`, `invoice_line`, `payment`, `dunning_event`, `staff`, `staff_role`, `approval` (four-eyes), `ticket`, `ticket_message`,
`ticket_attachment` (redaction acknowledged), `ticket_diagnostic`, `ticket_escalation`, `chat`, `chat_message`, `phone_call`,
`platform_component`, `incident` (maintenance ≥ 72 h ahead), `announcement`, `offboarding`, `audit_event`*.

## 7. Security and access

### 7.1 Database accounts and roles per firm

Created by [`db/roles/apply.sh`](../../db/roles/apply.sh), run by a MySQL admin. `bootstrap <code>` creates the database and its owner;
`grants <code> [logins]` (re)creates the roles and every grant from what `information_schema` shows, and is re-run after every
migration ([`firm_grants.sql`](../../db/roles/firm_grants.sql) is the only place grants are defined). MySQL roles are server-wide,
hence the firm prefix. GRANT cannot be prepared, so the `.sql` files print the statements and `apply.sh` pipes them into a second client.

| Account / role | Grants | Used by |
|---|---|---|
| `firm_<code>_owner`@`%` | `ALL` on `firm_<code>.*`, nothing else. Applies migrations, so it is the **DEFINER** of every view, routine and trigger. Created `ACCOUNT LOCK`; unlocked only during migrations | migration job |
| `firm_<code>_app` | SELECT/INSERT/UPDATE; INSERT-only on append-only tables; DELETE only on link tables; column-level SELECT on `iam_session` without `token_hash`; no credentials or MFA secrets; EXECUTE on plain functions | workspace API and workers |
| `firm_<code>_portal` | SELECT on `ptl_v_*` and EXECUTE on the public `ptl_*` procedures. **No table privileges.** | client portal API |
| `firm_<code>_report` | SELECT on tables and views except secrets, invites, integrations and portal views | reports and exports (read replica) |
| `firm_<code>_retention` | UPDATE/DELETE on business tables; EXECUTE on `sys_drop_expired_partition`, `sys_list_expired_partitions` | approved retention runs |
| `firm_<code>_auth` | credentials, MFA, sessions, login events, invites | sign-in service |

Service logins get roles with **no default role** (`SET DEFAULT ROLE NONE`, server `activate_all_roles_on_login = OFF`), so a
connection that forgets `SET ROLE 'firm_<code>_<role>'` has no privileges at all. Per request the API runs `SET ROLE …; USE firm_<code>;`
and sets `@app_user_id` (portal: also `@app_client_id`, `@app_session_id`); the pool runs `RESET CONNECTION` before reuse.
A role of one firm has **no privileges** on any other firm's database. That, not a WHERE clause, is the isolation guarantee.
Views and routines run as their DEFINER (the owner), so a role needs only SELECT on the view or EXECUTE on the routine.
DELETE is withheld at grant level because any session can set `@app_retention_run`, which `sys_forbid_delete` reads.
`validate.sh` checks that every view, routine and trigger has the firm owner as DEFINER and that no other account has database-level grants.

**Portal API** ([`15_portal_api.sql`](../../db/firm/15_portal_api.sql)). Per request the portal API sets
`@app_user_id`, `@app_client_id`, `@app_session_id` and `@app_session_token_hash`; every view and procedure re-checks a live, unrevoked `client_portal` session
whose token hash matches
(`iam_session`) plus an active membership, and answers “Not found, or no access” for anything else, so ids and titles never leak.
Each procedure is its own transaction (it rolls back and re-raises on any error), returns new ids through `OUT` parameters, and takes
id lists as JSON arrays of UUID strings. Errors use SQLSTATE `42501` (not found or no access), `22023` (invalid input), `55000`
(wrong state) and `23505` (duplicate). Internal routines are named `ptl_i_*` and are never granted.

| Procedure | Screen | Effect |
|---|---|---|
| `ptl_mark_action_viewed` | #portal-action | sent → viewed |
| `ptl_respond_action` | #portal-ack, -approve, -answer | acknowledge → completed; approve / ask for changes (comment + version seen) / answer → responded |
| `ptl_submit_upload` | #portal-upload | Internal document, status scanning, scan pending; action → responded; expected document → received; retry with same checksum returns the same document; type and size from `upload.limits` |
| `ptl_send_message`, `ptl_request_call` | #portal-messages | new or reply; attachments only from the user’s visible documents; audit records that a message was sent, never its text |
| `ptl_mark_message_read`, `ptl_mark_updates_read`, `ptl_mark_notifications_read` | messages, updates | read receipts |
| `ptl_update_profile`, `ptl_set_notification_preference` | #portal-profile | name and phone; email cannot be switched off for `notifications.always_email` events |
| `ptl_invite_colleague`, `ptl_set_colleague_matters`, `ptl_remove_colleague` | #portal-users (client admin) | only within the admin’s own visible matters; firm approval when `portal.client_user_needs_firm_approval` |

Each write records an `aud_event` (actor type client) and a `sys_outbox` event for the notification service.
Extra read views: `ptl_v_branding`, `ptl_v_my_organisations`, `ptl_v_profile`, `ptl_v_policy`, `ptl_v_preferences`,
`ptl_v_matter_contacts` (lawyer email/phone only when `portal.show_lawyer_contact`, FAQ Q97), `ptl_v_threads`, `ptl_v_messages`,
`ptl_v_notifications`, `ptl_v_colleagues`.

### 7.2 Authorisation model
`permission_code` (product-defined: `matter.read`, `ai.approve`, `client_update.approve`, `matter.close`, `matter.reopen`, …)
× `scope` (none / own / assigned / client_owned / practice_area / firm) per role, plus `acl_grant` for explicit allow/deny.
Restricted matters are visible only to the current team or an allow grant; any deny grant hides a matter whatever the role (ethical wall).
`acl_v_visible_matter` (and `acl_can_see_matter()` for one row) is the reference implementation for search, reports, exports and AI
retrieval (FR-047, FR-094, AI-001).
Search indexes store `acl_version` and are re-indexed when it changes (FR-049, DATA-012).

### 7.3 Encryption
Disk/cluster encryption at rest; TLS in transit (SEC-001). Per-firm KMS key for the bucket and for sensitive columns
(`iam_mfa_factor.secret_enc`). Passwords: argon2id hashes. Secrets for integrations: vault references only.

### 7.4 Client portal boundary
Portal reads only `ptl_v_*` views (DEFINER views that filter on the session; the portal role has no table grants). They return only: active memberships, permitted matters (restricted
excluded unless explicitly granted), verified + clean + client-visible documents or the user’s own uploads, approved updates,
sent actions addressed to the user, client-visible events. Internal notes, drafts, AI output, readiness and risk never appear.

### 7.5 Miaki isolation (CLAUDE.md rule 12, DESIGN_GUIDE §6.3)
- The control plane is a different database on a Miaki-only cluster, with no FEDERATED tables, cross-database views or replication from firm databases.
- Console roles have no grants on firm clusters; there is no “sign in as firm” row or permission anywhere.
- Usage arrives as totals only (`usage_daily`); support sees error references and redacted screenshots.
- **Residual risk to decide (PM + security):** platform engineers who operate the MySQL servers technically have admin access.
  Mitigations proposed: break-glass access with firm-admin approval and session recording (MySQL Enterprise Audit or the Percona /
  cloud audit log plugin), per-firm column/object encryption, and a contract clause. This must be written into the security proposal (SEC-015, TD-02).

## 8. State machines in the data

| Workflow | Stored as | Rules enforced in DB |
|---|---|---|
| Matter | `mat_matter.stage` + `sub_status`; transitions in `cfg_status_transition` (seeded from SRS §6.1 and DESIGN_GUIDE §5.2) | sub-status only in preparation/active; closed needs outcome; history append-only with reason |
| Client action (SRS §6.2) | `ptl_client_action.status`; Overdue derived in views | cancelled needs reason; sent needs `sent_at` |
| AI assessment (SRS §6.3) | `ai_assessment_version.status` | approved needs approver + time; rejected needs reason |
| Document | `doc_document.status`, `visibility` | AI drafts Internal; quarantined never shared; verified needs `verified_at` |
| Compliance | `cmp_obligation.status`; due bands derived | completion needs evidence; one next cycle per obligation |
| Firm (vendor) | `firm.lifecycle_status` + history (control plane) | suspension/offboarding reference an Owner approval |
| Support ticket | `ticket.status` (control plane) | resolved needs a resolution summary |

## 9. Maintenance runbook (DBA)

### 9.1 Daily / continuous jobs
| Job | What |
|---|---|
| Partition premake | `CALL sys_ensure_month_partitions('<table>', CURRENT_DATE, 3)` as the owner, for every partitioned table, every firm (run it monthly with the migration job, or schedule it). Alert if `pmax` has rows. |
| Outbox relay | publish `sys_outbox` rows; alert if oldest unpublished > 5 min. |
| Orphan check | `SELECT * FROM sys_orphan_check` per firm; non-zero → ticket to the owning module. |
| Workload snapshot | write `cap_workload_snapshot` for the day. |
| Reminders | build/send `cmp_reminder`, task and hearing reminders; escalate. |
| Cleanup | expired `iam_session`, `sys_idempotency`, published outbox partitions older than 1 month. |

### 9.2 Monthly
Seal the closed month of `aud_event` (row count + digest into `aud_partition_seal`, named `'aud_event.pYYYYMM'`), export partitions past
retention to cold storage (Parquet) and record `exported_ref`. The retention worker lists candidates with `CALL sys_list_expired_partitions()`,
a second person approves the `retention_run`, then the retention role calls
`CALL sys_drop_expired_partition('<table>', 'pYYYYMM', <run_id>)` ([`16_maintenance.sql`](../../db/firm/16_maintenance.sql)).
It refuses unless the partition is a monthly partition of a known log (never `pmax`), the policy has passed, the run covers it,
archive_cold partitions are sealed, exported and still match the sealed row count, no active legal hold touches a row, and (outbox)
every event is published. `DROP PARTITION` takes a short metadata lock on the table: run it in the maintenance window.

### 9.3 Migrations across many firm databases
- Same versioned files for every firm, applied by the firm's owner account (unlock → migrate → lock), then `apply.sh grants`.
  Progress per firm in `miaki_control.tenant_migration`.
- **DDL in MySQL is not transactional**: each statement commits on its own, so a failed file leaves the earlier statements applied.
  Keep one change per migration step, make it re-runnable, and always **expand → backfill → contract**: add nullable column / new table
  (all firms) → backfill in batches → switch code → drop old (later release). Different firms may be on different versions for hours.
- Use `ALGORITHM=INSTANT` (add/drop column) or `ALGORITHM=INPLACE, LOCK=NONE` (indexes) and say so in the statement, so MySQL refuses
  instead of silently copying the table; `lock_wait_timeout = 5` on every DDL session; gh-ost or pt-online-schema-change for a large
  table rebuild. Canary on the internal demo firm first, then 10 %, then all.

### 9.4 Backup and restore
- Cluster level: binary log archiving + daily physical backup (MySQL Enterprise Backup, Percona XtraBackup or the cloud service), PITR.
  RPO/RTO proposal needed (NFR-012, TD-09).
- Firm level: nightly MySQL Shell `util.dumpSchemas(["firm_<code>"])` (routines, triggers and events included) to the firm's bucket,
  encrypted with the firm key: single-firm restore without touching others, and the source for “Request full data export”.
  Restore into a database of the same name, as the firm owner, so DEFINERs stay valid.
- Restore drill quarterly and before go-live (NFR-011).

### 9.5 Tenant moves
Set `tenant_placement.read_only = true` → copy the firm database to the target cluster (MySQL Shell dump/load, or a replication channel
filtered to `firm_<code>` for a near-zero cut-over) → verify row counts and checksums → bootstrap the owner and run `apply.sh grants` on the
target → update `cluster_id`, bump `placement_version` (routers reload) → read-only off. Region never changes (trigger).

### 9.6 Offboarding and deletion
Offboarding gives 30 days of in-portal export. Then: `DROP DATABASE firm_<code>`, drop the owner account and the firm's roles, delete the
bucket, **destroy the firm KMS key** (crypto-shred: existing backups become unreadable), record `offboarding.database_dropped_at` and the
`certificate_ref`.

### 9.7 Tuning notes
InnoDB buffer pool sized to the hot set of all firms on the cluster; `innodb_file_per_table = ON` (default) so a dropped firm frees its
space; `table_open_cache` / `table_definition_cache` sized for ~150 objects × firms; Performance Schema and `sys` schema on for statement
digests; slow query log with `long_query_time = 1`; ProxySQL or the app pool with per-firm limits; `RESET CONNECTION` on return; review
unused indexes (`sys.schema_unused_indexes`) monthly; p95 < 2 s target (NFR-002) monitored per firm. Read replicas serve the report role.

## 10. Requirement traceability (main items)

| Requirement | Where |
|---|---|
| FR-001–003, FR-097–099 | `crm_*`, `note` (relationship), `crm_opportunity` |
| FR-004–011, FR-116 | `int_*`, `field_suggestion`, `record_link` (duplicates), `cfg_field_rule` |
| FR-012–025 | `mat_*`, `tsk_*`, `cal_*`, `doc_*`, `note`, `comm_v_log`, `saved_view`, archive columns |
| FR-026–038, AI-001–012 | `ai_*`, `ai_job_source`, `acl_v_visible_matter`, `doc_document` AI CHECK |
| FR-039–049 | `kn_*`, `record_link`, `ai_similar_result`, `acl_version` |
| FR-050–060 | `cap_*`, `mat_team_member`, `ai_recommendation`, `cfg_setting` capacity |
| FR-061–072 | `ptl_*`, `msg_*`, `ptl_v_*`, `ntf_preference` |
| FR-073–084 | `cmp_*`, `cfg_alert_rule`, `tpl_template` |
| FR-085–096, FR-123–126 | `rpt_v_*`, `kpi_definition`, `saved_view`, read replica |
| FR-100–102 | `iam_*`, `wf_approval_request` |
| FR-107–111 | `doc_version`, `doc_access_log` |
| FR-112–115 | `ntf_notification` |
| FR-117–122 | `aud_event`, `cfg_change_log`, `cfg_code.attrs.default_visibility` |
| DATA-001–010 | §5 conventions, `doc_version`, `field_suggestion` |
| SEC-AUTH-001–010 | `iam_*`, `acl_grant`, DB roles §7.1, portal views |
| SEC-010, NFR-018 | `cfg_retention_policy`, `legal_hold`, `retention_run`, partitions |
| Vendor decisions (Dec 2026) | `db/control` |

## 11. Product manager view: open decisions and how the design absorbs them

| Open item | Owner | Design impact if decided later |
|---|---|---|
| Retention durations (NFR-018, FAQ Q156) | Firm + legal | Config only (`cfg_retention_policy`). Placeholders marked “TO CONFIRM”. |
| Data residency / region (FAQ Q158, SEC-015) | Firm IT | Choose the cell; placement is per firm. **Must be decided before the first production firm** (region is immutable). |
| WhatsApp provider (FR-116, INT-002) | Firm + Miaki | New `source_kind`, new `sys_integration` kind; no new tables. |
| Email connector (INT-001) | Firm IT | Same as above; today it is pasted text. |
| External specialist / auditor views (BRD R11/R12, DESIGN_GUIDE §6.2) | Product | Already modelled: `user_type`, `access_expires_at`, `acl_grant` with `valid_to`. Only UI is missing. |
| Conflict check (TD-14) | Product | `mat_party` + FULLTEXT index ready; a new `conflict_check` module reads parties and clients. |
| Billing integration (INT-006, REP-10) | Product | New `bil_` module; finance viewer role exists with `matter.read = none`. |
| e-signature (INT-009) | Product | New `doc_signature` table on `doc_version`. |
| Semantic / vector search (Phase 2) | Architect | Separate per-firm vector index in the search service (MySQL 8.4 has no vector type), fed by the outbox; ACL via `acl_version`. |
| Readiness formula (FR-031) | Firm | `cfg_setting readiness.components`; stored breakdown on the matter. |
| Matter lifecycle (DESIGN_GUIDE §5.2 “pending confirmation against SRS §6.1”) | Firm | Transitions are rows; changing them is configuration. |
| Who reviews knowledge submissions | Firm | `iam_role_permission` `knowledge.review`; no schema change. |
| Superuser access by platform operators | PM + security | See §7.5; needs a written decision. |

### Phasing
- **MVP (Phase 1):** all firm modules above, control plane tables for onboarding, plans, support and status.
- **Phase 2:** vector search tables, workflow/SLA templates (`tpl_template` kinds), e-sign, richer relationship insight.
- **Phase 3:** connectors, licensed research, warehouse export per firm (FR-126, INT-010), more cells (or Vitess) as volume requires.

## 12. Next steps
1. Review ADR-01 (database per firm), ADR-04 (soft cross-module references) and ADR-05 (MySQL) with the architect; record decisions.
2. Write the workspace-side counterparts: firm approval of pending client users, lawyer review of client responses, and the
   auth service’s session creation (`iam_session.token_hash`, `portal`).
3. Decide with product whether rows in append-only evidence tables (status history, reviews, responses) are ever anonymised;
   today only whole partitions of the high-volume logs can leave.
4. Agree the permission catalogue (`permission_code` list) with product, then complete the seed matrix.
5. Decide region and retention before the first production firm.
6. Pick the managed MySQL service per region (it must allow `log_bin_trust_function_creators = 1`, roles, and partitioning), and the
   audit plugin for §7.5.

## 13. ADR-05: MySQL 8.4 instead of PostgreSQL 18 (7 Dec 2026)

**Decision:** the platform database is MySQL 8.4 LTS (InnoDB). Decided by the project on 7 Dec 2026; the design was ported the same day.

**What stayed the same:** tenancy (one database per firm, separate Miaki control plane), every table and rule, the module prefixes and
soft references, the outbox, partitioned logs, no hard delete, append-only audit, the portal boundary and the role split.

**What changed, and why it is still safe:**

| PostgreSQL feature | MySQL replacement | Note |
|---|---|---|
| schema per firm, `search_path` | database per firm, `USE firm_<code>` | same isolation; roles are per firm |
| `uuidv7()` | app-generated v7 in `BINARY(16)`; `sys_uuid_v7()` in procedures | 16 bytes, ordered |
| `SECURITY DEFINER` functions + owner role | DEFINER views/routines; locked owner account | `validate.sh` checks every DEFINER |
| `SET LOCAL` GUCs per transaction | `@app_*` session variables + `RESET CONNECTION` | the pool must reset |
| partial unique indexes | virtual column + UNIQUE | §5.1 |
| `text[]`, GIN, trigram, `tsvector` | JSON arrays + multi-valued indexes; FULLTEXT | fuzzy matching moves to search |
| `DETACH PARTITION`, `DEFAULT` partition | `DROP PARTITION`, `pmax` partition | §4.4 |
| transactional DDL, `NOT VALID` | non-transactional DDL; `foreign_key_checks = 0` for optional FKs | §9.3 |
| `GRANT … ON ALL TABLES`, `\gexec` | statements generated from `information_schema`, piped | `apply.sh` |
| Citus schema sharding | cells + whole-firm moves; Vitess if one firm spans clusters | §4.1 |

**Costs accepted:** no transactional migrations (more care in §9.3), no row-level security or security-barrier views (the portal boundary
rests on DEFINER views + no table grants, which `validate.sh` tests), session variables can be set by any session (so DELETE stays
withheld at grant level), and fuzzy duplicate search leaves the database.

## Review fixes (2026-12)

- **Logins:** one login per firm role (`apply.sh` refuses a second role), so `SET ROLE ALL` cannot cross firms.
- **Matter visibility:** `acl_v_visible_matter` honours the role assignment scope (`iam_user_role.scope_type/scope_id`), ignores archived
  roles, and applies the permission scope: `own`/`assigned` = active matter team; `client_owned` = relationship partner;
  `practice_area` = the assignment's practice area or the user's `cap_profile_practice_area`.
- **Four-eyes:** `wf_approval_request` is decided once, by `@app_user_id`, never the requester; `retention_run` cannot reach
  approved/running/completed without an approved request decided by someone other than its creator; the retention role is read-only on
  holds, approvals, policies and configuration. `legal_hold` can only be released, by `@app_user_id`, and never deleted.
- **Records that never change:** `doc_version` stored file; `ai_assessment_version.ai_content` and decided versions;
  `ptl_client_update` after `approved_sent` (withdraw only) and its `ai_draft`; `msg_message` edits keep the old text in
  `msg_message_revision`. Current-version pointers are composite FKs (the version must belong to the same parent); a template's current
  version must be approved.
- **Matter workflow:** stage/sub-status changes must be active `cfg_status_transition` rows, need `@app_change_reason` and write
  `mat_status_history`; `lead_user_id` follows the active Lead in `mat_team_member`. Assessment may go On Hold.
- **Portal:** session token hash checked; approvals must send the version seen and it must still be current; profile NULL phone keeps it;
  `ptl_v_events` shows the event-type label, not the internal title; `ptl_matter_access` keeps one row per grant period.
- **One owner per fact:** removed `crm_client.primary_contact_id`, `crm_contact.user_id`, the `legal_hold` booleans,
  `tenant_placement.migration_version`, `subscription.addons` (now `subscription_addon`); `int_request.current_step` is generated;
  `tsk_task`, `cal_event`, `cmp_obligation` use `visibility` like documents.
- **Other:** prose columns are TEXT; all-day events store `start_date/end_date`; firm-local "today" via `sys_firm_today()`;
  `int_source.source_ref` (FR-009); `doc_access_log.matter_id` (covered by matter holds); task dependency cycles refused;
  `int_team_member` removal kept on record; `sys_orphan_check` covers more soft references.
