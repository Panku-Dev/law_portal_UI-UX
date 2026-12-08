-- =============================================================================
-- FIRM SCHEMA · 00 · Platform kernel (shared by every module)
-- -----------------------------------------------------------------------------
-- One PostgreSQL schema per law firm (tenant), e.g. firm_acme. Every file in
-- db/firm/ is applied, in order, to each firm schema:
--
--   SET search_path TO firm_acme, public;
--   \i db/firm/00_platform.sql  ... \i db/firm/20_seed_starter_pack.sql
--
-- Target: PostgreSQL 18+ (uuidv7()), optional Citus 12+ schema-based sharding.
-- Once per DATABASE (DBA, not per firm):  CREATE EXTENSION IF NOT EXISTS pg_trgm;
--
-- Conventions (see docs/database/DATABASE_DESIGN.md §5):
--   * Table prefix = module (iam_, cfg_, crm_, int_, mat_, tsk_, cal_, doc_, ai_,
--     kn_, cap_, ptl_, msg_, cmp_, ntf_, aud_, acl_, sys_).
--   * Hard FOREIGN KEYs only inside a module. References to another module are
--     "soft": a uuid column, indexed, validated by the app and by the nightly
--     orphan check (sys_orphan_check). This keeps modules separable.
--   * Ids: uuid v7 (time-ordered, globally unique, shard-safe). Human numbers
--     (MTR-2026-0142) come from sys_next_ref(), never from sequences.
--   * Timestamps are timestamptz stored in UTC; display in firm_profile.timezone.
--   * No hard delete on business records (SRS FR-024): archive columns + trigger.
--   * Platform-fixed states use CHECK; firm vocabulary lives in cfg_code.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Helper: keep updated_at and row_version (optimistic locking, NFR-019) current.
-- The app updates with  ... WHERE id = $1 AND row_version = $2  and treats
-- 0 rows as a concurrent-edit conflict (ERR-008).
-- ---------------------------------------------------------------------------
CREATE FUNCTION sys_touch() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at  := now();
  NEW.row_version := OLD.row_version + 1;
  RETURN NEW;
END $$;

-- Helper: block hard deletes (FR-024). Only an approved retention run sets
-- app.retention_run = 'on' for its own transaction.
CREATE FUNCTION sys_forbid_delete() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF coalesce(current_setting('app.retention_run', true), '') <> 'on' THEN
    RAISE EXCEPTION 'Hard delete is not allowed on %; archive the record instead (SRS FR-024)', TG_TABLE_NAME
      USING ERRCODE = 'insufficient_privilege';
  END IF;
  RETURN OLD;
END $$;

-- Helper: append-only tables (audit, status history, access logs) (FR-118).
CREATE FUNCTION sys_append_only() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION '% is append-only; record a correcting event instead', TG_TABLE_NAME
    USING ERRCODE = 'insufficient_privilege';
END $$;

-- Helper: attach the standard triggers to a table that has updated_at + row_version.
CREATE FUNCTION sys_attach_std_triggers(p_table regclass, p_no_delete boolean DEFAULT true)
RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE format('CREATE TRIGGER trg_touch BEFORE UPDATE ON %s FOR EACH ROW EXECUTE FUNCTION sys_touch()', p_table);
  IF p_no_delete THEN
    EXECUTE format('CREATE TRIGGER trg_no_delete BEFORE DELETE ON %s FOR EACH ROW EXECUTE FUNCTION sys_forbid_delete()', p_table);
  END IF;
END $$;

-- Helper: make a table append-only.
CREATE FUNCTION sys_make_append_only(p_table regclass)
RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  EXECUTE format('CREATE TRIGGER trg_append_only BEFORE UPDATE OR DELETE ON %s FOR EACH ROW EXECUTE FUNCTION sys_append_only()', p_table);
END $$;

-- ---------------------------------------------------------------------------
-- Human-readable reference numbers, per firm: MTR-2026-0142, INT-2026-0388,
-- CL-0412. Gap-free inside a committed transaction; shard-safe because the
-- counter lives inside the firm schema.
-- ---------------------------------------------------------------------------
CREATE TABLE sys_counter (
  scope       text    NOT NULL,              -- 'MTR', 'INT', 'CL', 'CA', 'OB', 'KN'
  period      text    NOT NULL DEFAULT '',   -- '2026' for yearly numbering, '' for running
  last_value  integer NOT NULL DEFAULT 0,
  PRIMARY KEY (scope, period)
);

CREATE FUNCTION sys_next_ref(p_scope text, p_period text DEFAULT '', p_width integer DEFAULT 4)
RETURNS text
LANGUAGE plpgsql
SET search_path FROM CURRENT AS $$
DECLARE
  v integer;
BEGIN
  INSERT INTO sys_counter AS c (scope, period, last_value)
  VALUES (p_scope, p_period, 1)
  ON CONFLICT (scope, period) DO UPDATE SET last_value = c.last_value + 1
  RETURNING c.last_value INTO v;
  RETURN p_scope
      || CASE WHEN p_period <> '' THEN '-' || p_period ELSE '' END
      || '-' || lpad(v::text, p_width, '0');
END $$;

-- ---------------------------------------------------------------------------
-- Monthly range partitions for high-volume, time-ordered tables.
-- Production: pg_partman can own this; this function is the fallback and is
-- what the maintenance job calls (premake 3 months ahead).
-- ---------------------------------------------------------------------------
CREATE FUNCTION sys_ensure_month_partitions(p_parent regclass, p_from date, p_months integer)
RETURNS integer
LANGUAGE plpgsql AS $$
DECLARE
  v_schema  text;
  v_table   text;
  v_part    text;
  v_start   date;
  v_end     date;
  v_created integer := 0;
BEGIN
  SELECT n.nspname, c.relname INTO v_schema, v_table
  FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
  WHERE c.oid = p_parent;

  FOR i IN 0 .. p_months - 1 LOOP
    v_start := (date_trunc('month', p_from) + make_interval(months => i))::date;
    v_end   := (v_start + interval '1 month')::date;
    v_part  := v_table || '_p' || to_char(v_start, 'YYYYMM');
    IF to_regclass(format('%I.%I', v_schema, v_part)) IS NULL THEN
      EXECUTE format('CREATE TABLE %I.%I PARTITION OF %I.%I FOR VALUES FROM (%L) TO (%L)',
                     v_schema, v_part, v_schema, v_table,
                     v_start::text || ' 00:00:00+00', v_end::text || ' 00:00:00+00');
      v_created := v_created + 1;
    END IF;
  END LOOP;
  RETURN v_created;
END $$;

-- ---------------------------------------------------------------------------
-- Transactional outbox: every module writes its domain events here in the same
-- transaction as the change. Consumers: notifications, search index, audit
-- enrichment, reporting, usage metering. This is the main decoupling seam.
-- ---------------------------------------------------------------------------
CREATE TABLE sys_outbox (
  id             uuid        NOT NULL DEFAULT uuidv7(),
  created_at     timestamptz NOT NULL DEFAULT now(),
  module         text        NOT NULL,             -- 'matter', 'document', ...
  aggregate_type text        NOT NULL,             -- 'matter'
  aggregate_id   uuid        NOT NULL,
  event_type     text        NOT NULL,             -- 'matter.status_changed'
  event_version  smallint    NOT NULL DEFAULT 1,   -- payload contract version
  payload        jsonb       NOT NULL,
  actor_id       uuid,
  request_id     text,
  published_at   timestamptz,
  attempts       smallint    NOT NULL DEFAULT 0,
  last_error     text,
  PRIMARY KEY (id, created_at)
) PARTITION BY RANGE (created_at);

CREATE TABLE sys_outbox_default PARTITION OF sys_outbox DEFAULT;
CREATE INDEX ix_sys_outbox_pending ON sys_outbox (created_at) WHERE published_at IS NULL;
CREATE INDEX ix_sys_outbox_aggregate ON sys_outbox (aggregate_type, aggregate_id);

-- Idempotent writes for retries and imports (NFR-010, ERR-003, ERR-007).
CREATE TABLE sys_idempotency (
  idem_key      text        PRIMARY KEY,
  actor_id      uuid,
  request_hash  text        NOT NULL,
  status_code   integer,
  response      jsonb,
  created_at    timestamptz NOT NULL DEFAULT now(),
  expires_at    timestamptz NOT NULL
);
CREATE INDEX ix_sys_idempotency_expiry ON sys_idempotency (expires_at);

-- ---------------------------------------------------------------------------
-- Generic links between records of any module (loose coupling).
-- Examples: knowledge item ↔ matter ("Link to current matter"), intake ↔ intake
-- ("possible duplicate"), intake ↔ past matter ("used as reference").
-- ---------------------------------------------------------------------------
CREATE TABLE record_link (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  from_type       text        NOT NULL,   -- context registry type: 'matter', 'intake', 'knowledge_item', ...
  from_id         uuid        NOT NULL,
  to_type         text        NOT NULL,
  to_id           uuid,                   -- null when the target is outside the platform
  to_external_ref text,                   -- e.g. a published judgment citation '73 DLR (HCD) 214'
  link_type       text        NOT NULL,   -- 'knowledge_reference', 'possible_duplicate', 'used_as_reference', 'related'
  reason          text,
  origin          text        NOT NULL DEFAULT 'user' CHECK (origin IN ('user', 'ai', 'system')),
  created_at      timestamptz NOT NULL DEFAULT now(),
  created_by      uuid,
  removed_at      timestamptz,
  removed_by      uuid,
  remove_reason   text,
  CHECK (to_id IS NOT NULL OR to_external_ref IS NOT NULL)
);
CREATE UNIQUE INDEX ux_record_link_active
  ON record_link (from_type, from_id, to_type, to_id, link_type)
  WHERE removed_at IS NULL AND to_id IS NOT NULL;
CREATE INDEX ix_record_link_from ON record_link (from_type, from_id) WHERE removed_at IS NULL;
CREATE INDEX ix_record_link_to   ON record_link (to_type, to_id)     WHERE removed_at IS NULL;

-- ---------------------------------------------------------------------------
-- Generic notes (SRS "Note"): matter internal notes, client relationship notes,
-- hearing notes. Internal notes can never be client visible (FR-019).
-- ---------------------------------------------------------------------------
CREATE TABLE note (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  context_type     text        NOT NULL,   -- 'matter', 'client', 'intake', 'obligation', 'event'
  context_id       uuid        NOT NULL,
  matter_id        uuid,                   -- → mat_matter (soft), denormalised for scoping
  client_id        uuid,                   -- → crm_client (soft), denormalised for scoping
  note_type        text        NOT NULL DEFAULT 'internal'
                   CHECK (note_type IN ('internal', 'relationship', 'hearing', 'research')),
  visibility_scope text        NOT NULL DEFAULT 'matter_team'
                   CHECK (visibility_scope IN ('matter_team', 'lead_and_partners', 'partner_only',
                                               'me_only', 'team', 'client_visible')),
  body_html        text        NOT NULL,
  body_text        text,                   -- plain text for search
  ai_origin        boolean     NOT NULL DEFAULT false,  -- AI suggestion: "verify before use"
  ai_job_id        uuid,                   -- → ai_job (soft)
  verified_at      timestamptz,
  verified_by      uuid,
  source_link      jsonb,
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  archived_at      timestamptz,
  archived_by      uuid,
  archive_reason   text,
  CONSTRAINT ck_note_internal_never_client CHECK (note_type <> 'internal' OR visibility_scope <> 'client_visible')
);
CREATE INDEX ix_note_context ON note (context_type, context_id, created_at DESC) WHERE archived_at IS NULL;
CREATE INDEX ix_note_matter  ON note (matter_id) WHERE matter_id IS NOT NULL;
CREATE INDEX ix_note_client  ON note (client_id) WHERE client_id IS NOT NULL;
SELECT sys_attach_std_triggers('note');

-- ---------------------------------------------------------------------------
-- Generic checklist items: closing checklist, hearing preparation, obligation
-- renewal checklist, client action checklist, intake verification.
-- ---------------------------------------------------------------------------
CREATE TABLE chk_item (
  id                   uuid        PRIMARY KEY DEFAULT uuidv7(),
  context_type         text        NOT NULL,
  context_id           uuid        NOT NULL,
  checklist_code       text        NOT NULL,   -- 'closing', 'hearing_prep', 'obligation', 'client_action', 'intake_verify'
  template_version_id  uuid,                   -- → tpl_template_version (soft)
  label                text        NOT NULL,
  is_required          boolean     NOT NULL DEFAULT true,
  sort                 smallint    NOT NULL DEFAULT 0,
  status               text        NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'done', 'not_applicable')),
  done_at              timestamptz,
  done_by              uuid,
  evidence_document_id uuid,                   -- → doc_document (soft)
  note                 text,
  created_at           timestamptz NOT NULL DEFAULT now(),
  created_by           uuid,
  updated_at           timestamptz NOT NULL DEFAULT now(),
  updated_by           uuid,
  row_version          integer     NOT NULL DEFAULT 1
);
CREATE INDEX ix_chk_item_context ON chk_item (context_type, context_id, checklist_code, sort);
SELECT sys_attach_std_triggers('chk_item', false);
