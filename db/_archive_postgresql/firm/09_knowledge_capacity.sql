-- =============================================================================
-- FIRM SCHEMA · 09 · Knowledge and archive (M4) + Resource capacity (M5)
-- Knowledge: only approved items are searchable; permission and retention
-- changes re-index or remove items (FR-039..049).
-- Capacity: operational indicator, never a performance rating (FR-050..060).
-- =============================================================================

CREATE TABLE kn_item (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  item_no          text        NOT NULL UNIQUE,            -- KN-0091
  source_type      text        NOT NULL CHECK (source_type IN ('matter', 'opinion', 'research', 'hearing_note',
                                                               'template', 'draft', 'case_study')),
  source_id        uuid,                                   -- matter / document id (soft)
  matter_id        uuid,                                   -- → mat_matter (soft)
  title            text        NOT NULL,
  summary          text,
  outcome          text,
  practice_area_id uuid,
  matter_type_id   uuid,
  court            text,
  decided_year     smallint,
  jurisdiction     text,
  industry         text,
  tags             text[]      NOT NULL DEFAULT '{}',
  confidentiality  text        NOT NULL DEFAULT 'standard' CHECK (confidentiality IN ('standard', 'restricted')),
  status           text        NOT NULL DEFAULT 'submitted'
                   CHECK (status IN ('submitted', 'in_review', 'approved', 'returned', 'retired')),
  submitted_by     uuid,
  submitted_at     timestamptz NOT NULL DEFAULT now(),
  reviewed_by      uuid,
  reviewed_at      timestamptz,
  return_reason    text,
  index_status     text        NOT NULL DEFAULT 'pending'
                   CHECK (index_status IN ('pending', 'indexed', 'stale', 'removed', 'error')),
  indexed_at       timestamptz,
  acl_version      integer     NOT NULL DEFAULT 1,
  reuse_count      integer     NOT NULL DEFAULT 0,
  retention_until  date,
  search_tsv       tsvector GENERATED ALWAYS AS (
                     to_tsvector('simple', coalesce(title, '') || ' ' || coalesce(summary, '') || ' ' ||
                                           coalesce(outcome, ''))) STORED,
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  archived_at      timestamptz,
  archived_by      uuid,
  archive_reason   text,
  CHECK (status <> 'returned' OR return_reason IS NOT NULL),
  CHECK (status <> 'approved' OR reviewed_at IS NOT NULL)
);
CREATE INDEX ix_kn_item_approved ON kn_item (practice_area_id, decided_year) WHERE status = 'approved';
CREATE INDEX ix_kn_item_review   ON kn_item (submitted_at) WHERE status IN ('submitted', 'in_review');
CREATE INDEX ix_kn_item_reindex  ON kn_item (updated_at) WHERE index_status IN ('pending', 'stale', 'error');
CREATE INDEX ix_kn_item_tags     ON kn_item USING gin (tags);
CREATE INDEX ix_kn_item_search   ON kn_item USING gin (search_tsv);
SELECT sys_attach_std_triggers('kn_item');

-- Approved documents that make up a knowledge record (restricted ones counted, not listed).
CREATE TABLE kn_item_document (
  item_id     uuid    NOT NULL REFERENCES kn_item (id),
  document_id uuid    NOT NULL,                            -- → doc_document (soft)
  sort        smallint NOT NULL DEFAULT 0,
  PRIMARY KEY (item_id, document_id)
);

-- Search / open / link / reuse events for REP-06. Monthly partitions.
CREATE TABLE kn_usage_event (
  id           uuid        NOT NULL DEFAULT uuidv7(),
  occurred_at  timestamptz NOT NULL DEFAULT now(),
  user_id      uuid        NOT NULL,
  event_type   text        NOT NULL CHECK (event_type IN ('search', 'open', 'link', 'use_as_reference', 'feedback')),
  item_id      uuid,
  practice_area_id uuid,
  query_text   text,                                       -- retention-limited
  filters      jsonb,
  result_count integer,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);
CREATE TABLE kn_usage_event_default PARTITION OF kn_usage_event DEFAULT;
CREATE INDEX ix_kn_usage_item ON kn_usage_event (item_id, occurred_at) WHERE item_id IS NOT NULL;
SELECT sys_make_append_only('kn_usage_event');

-- ---------------------------------------------------------------------------
-- Capacity
-- ---------------------------------------------------------------------------
-- Skills profile (FR-051). Feeds team recommendations; never a rating.
CREATE TABLE cap_profile (
  user_id          uuid        PRIMARY KEY,                -- → iam_user (soft)
  seniority        text,                                   -- cfg_code 'seniority'
  years_practice   smallint,
  start_date       date,
  courts           text[]      NOT NULL DEFAULT '{}',
  expertise        text[]      NOT NULL DEFAULT '{}',
  prior_experience text,
  capacity_points  numeric(6,1),                           -- personal capacity; null = firm default (cfg_setting capacity.*)
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1
);
CREATE TRIGGER trg_touch BEFORE UPDATE ON cap_profile FOR EACH ROW EXECUTE FUNCTION sys_touch();

CREATE TABLE cap_profile_practice_area (
  user_id          uuid NOT NULL REFERENCES cap_profile (user_id),
  practice_area_id uuid NOT NULL,                          -- → cfg_practice_area (soft)
  PRIMARY KEY (user_id, practice_area_id)
);
CREATE INDEX ix_cap_ppa_area ON cap_profile_practice_area (practice_area_id);

-- Daily workload snapshot (computed from matters, tasks, hearings, meetings with
-- the weights in cfg_setting 'capacity'). Live screens compute on read; this
-- table feeds trends (REP-04). Recalculated when weights change.
CREATE TABLE cap_workload_snapshot (
  user_id         uuid         NOT NULL,
  as_of           date         NOT NULL,
  active_matters  smallint     NOT NULL DEFAULT 0,
  lead_matters    smallint     NOT NULL DEFAULT 0,
  open_tasks      smallint     NOT NULL DEFAULT 0,
  overdue_tasks   smallint     NOT NULL DEFAULT 0,
  hearings_7d     smallint     NOT NULL DEFAULT 0,
  meetings_7d     smallint     NOT NULL DEFAULT 0,
  load_points     numeric(7,1) NOT NULL,
  utilisation_pct numeric(5,1) NOT NULL,
  band            text         NOT NULL CHECK (band IN ('available', 'busy', 'over_capacity')),
  weights_version integer      NOT NULL,                  -- cfg_setting row_version used
  PRIMARY KEY (user_id, as_of)
);
CREATE INDEX ix_cap_snapshot_day ON cap_workload_snapshot (as_of);
