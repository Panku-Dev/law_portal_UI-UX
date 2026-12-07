-- =============================================================================
-- FIRM DATABASE · 09 · Knowledge and archive (M4) + Resource capacity (M5)
-- Knowledge: only approved items are searchable; permission and retention
-- changes re-index or remove items (FR-039..049).
-- Capacity: operational indicator, never a performance rating (FR-050..060).
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE kn_item (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  item_no          VARCHAR(64)   NOT NULL UNIQUE,            -- KN-0091
  source_type      VARCHAR(64)   NOT NULL CHECK (source_type IN ('matter', 'opinion', 'research', 'hearing_note',
                                                               'template', 'draft', 'case_study')),
  source_id        BINARY(16),                                   -- matter / document id (soft)
  matter_id        BINARY(16),                                   -- → mat_matter (soft)
  title            VARCHAR(300)  NOT NULL,
  summary          TEXT,
  outcome          VARCHAR(64),
  practice_area_id BINARY(16),
  matter_type_id   BINARY(16),
  court            VARCHAR(255),
  decided_year     SMALLINT,
  jurisdiction     VARCHAR(255),
  industry         VARCHAR(64),
  tags             JSON                  CHECK (JSON_TYPE(tags) = 'ARRAY'),    -- NULL = no tags (see 05_matter.sql)
  confidentiality  VARCHAR(64)   NOT NULL DEFAULT 'standard' CHECK (confidentiality IN ('standard', 'restricted')),
  status           VARCHAR(64)   NOT NULL DEFAULT 'submitted'
                   CHECK (status IN ('submitted', 'in_review', 'approved', 'returned', 'retired')),
  submitted_by     BINARY(16),
  submitted_at     DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  reviewed_by      BINARY(16),
  reviewed_at      DATETIME(6),
  return_reason    VARCHAR(1000),
  index_status     VARCHAR(64)   NOT NULL DEFAULT 'pending'
                   CHECK (index_status IN ('pending', 'indexed', 'stale', 'removed', 'error')),
  indexed_at       DATETIME(6),
  acl_version      INTEGER       NOT NULL DEFAULT 1,
  reuse_count      INTEGER       NOT NULL DEFAULT 0,
  retention_until  DATE,
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  archived_at      DATETIME(6),
  archived_by      BINARY(16),
  archive_reason   VARCHAR(1000),
  CHECK (status <> 'returned' OR return_reason IS NOT NULL),
  CHECK (status <> 'approved' OR reviewed_at IS NOT NULL)
);
CREATE INDEX ix_kn_item_approved ON kn_item (practice_area_id, decided_year);
CREATE INDEX ix_kn_item_review   ON kn_item (submitted_at);
CREATE INDEX ix_kn_item_reindex  ON kn_item (updated_at);
CREATE INDEX ix_kn_item_tags ON kn_item ((CAST(tags AS CHAR(100) ARRAY)));
CREATE FULLTEXT INDEX ft_kn_item ON kn_item (title, summary, outcome);
CREATE TRIGGER kn_item_no_delete BEFORE DELETE ON kn_item FOR EACH ROW CALL sys_forbid_delete('kn_item');

-- Approved documents that make up a knowledge record (restricted ones counted, not listed).
CREATE TABLE kn_item_document (
  item_id     BINARY(16) NOT NULL,
  document_id BINARY(16) NOT NULL,                            -- → doc_document (soft)
  sort        SMALLINT   NOT NULL DEFAULT 0,
  PRIMARY KEY (item_id, document_id),
  FOREIGN KEY (item_id) REFERENCES kn_item (id)
);

-- Search / open / link / reuse events for REP-06. Monthly partitions.
CREATE TABLE kn_usage_event (
  id               BINARY(16)   NOT NULL DEFAULT (UUID_TO_BIN(UUID(), 1)),
  occurred_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  user_id          BINARY(16)   NOT NULL,
  event_type       VARCHAR(100) NOT NULL CHECK (event_type IN ('search', 'open', 'link', 'use_as_reference', 'feedback')),
  item_id          BINARY(16),
  practice_area_id BINARY(16),
  query_text       TEXT,                                       -- retention-limited
  filters          JSON,
  result_count     INTEGER,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE COLUMNS (occurred_at) (PARTITION pmax VALUES LESS THAN (MAXVALUE));
CREATE INDEX ix_kn_usage_item ON kn_usage_event (item_id, occurred_at);
CREATE TRIGGER kn_usage_event_no_update BEFORE UPDATE ON kn_usage_event FOR EACH ROW CALL sys_append_only('kn_usage_event');
CREATE TRIGGER kn_usage_event_no_delete BEFORE DELETE ON kn_usage_event FOR EACH ROW CALL sys_append_only('kn_usage_event');

-- ---------------------------------------------------------------------------
-- Capacity
-- ---------------------------------------------------------------------------
-- Skills profile (FR-051). Feeds team recommendations; never a rating.
CREATE TABLE cap_profile (
  user_id          BINARY(16)   PRIMARY KEY,                -- → iam_user (soft)
  seniority        VARCHAR(64),                                   -- cfg_code 'seniority'
  years_practice   SMALLINT,
  start_date       DATE,
  courts           JSON                 NOT NULL DEFAULT (JSON_ARRAY()),
  expertise        JSON                 NOT NULL DEFAULT (JSON_ARRAY()),
  prior_experience TEXT,
  capacity_points  DECIMAL(6,1),                           -- personal capacity; null = firm default (cfg_setting capacity.*)
  updated_at       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER      NOT NULL DEFAULT 1
);

CREATE TABLE cap_profile_practice_area (
  user_id          BINARY(16) NOT NULL,
  practice_area_id BINARY(16) NOT NULL,                          -- → cfg_practice_area (soft)
  PRIMARY KEY (user_id, practice_area_id),
  FOREIGN KEY (user_id) REFERENCES cap_profile (user_id)
);
CREATE INDEX ix_cap_ppa_area ON cap_profile_practice_area (practice_area_id);

-- Daily workload snapshot (computed from matters, tasks, hearings, meetings with
-- the weights in cfg_setting 'capacity'). Live screens compute on read; this
-- table feeds trends (REP-04). Recalculated when weights change.
CREATE TABLE cap_workload_snapshot (
  user_id         BINARY(16)   NOT NULL,
  as_of           DATE         NOT NULL,
  active_matters  SMALLINT     NOT NULL DEFAULT 0,
  lead_matters    SMALLINT     NOT NULL DEFAULT 0,
  open_tasks      SMALLINT     NOT NULL DEFAULT 0,
  overdue_tasks   SMALLINT     NOT NULL DEFAULT 0,
  hearings_7d     SMALLINT     NOT NULL DEFAULT 0,
  meetings_7d     SMALLINT     NOT NULL DEFAULT 0,
  load_points     DECIMAL(7,1) NOT NULL,
  utilisation_pct DECIMAL(5,1) NOT NULL,
  band            VARCHAR(255) NOT NULL CHECK (band IN ('available', 'busy', 'over_capacity')),
  weights_version INTEGER      NOT NULL,                  -- cfg_setting row_version used
  PRIMARY KEY (user_id, as_of)
);
CREATE INDEX ix_cap_snapshot_day ON cap_workload_snapshot (as_of);
