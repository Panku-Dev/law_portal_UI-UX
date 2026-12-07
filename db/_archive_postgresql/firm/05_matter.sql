-- =============================================================================
-- FIRM SCHEMA · 05 · Matter and case management (module M2)
-- Lifecycle (DESIGN_GUIDE §5.2): Intake → Assessment → Preparation → Active →
-- Completed → Closed, plus Cancelled. Awaiting client, Hearing scheduled and
-- On hold are temporary sub-statuses shown on the current stage.
-- Requirements: FR-012..025, FR-056, FR-059, SEC-AUTH-005, FAQ Q41..Q50.
-- =============================================================================

CREATE TABLE mat_matter (
  id                  uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_no           text        NOT NULL UNIQUE,         -- MTR-2026-0142
  client_id           uuid        NOT NULL,                -- → crm_client (soft)
  title               text        NOT NULL,
  client_title        text,                                -- client-facing title for the portal (optional)
  matter_type_id      uuid        NOT NULL,                -- → cfg_matter_type
  practice_area_id    uuid        NOT NULL,                -- → cfg_practice_area
  jurisdiction        text,
  forum               text,                                -- court / tribunal / authority
  case_ref            text,                                -- court case number
  stage               text        NOT NULL DEFAULT 'intake'
                      CHECK (stage IN ('intake', 'assessment', 'preparation', 'active', 'completed', 'closed', 'cancelled')),
  sub_status          text        CHECK (sub_status IN ('awaiting_client', 'hearing_scheduled', 'on_hold')),
  priority            text        NOT NULL,                -- cfg_code 'priority' (high / medium / low)
  confidentiality     text        NOT NULL DEFAULT 'standard' CHECK (confidentiality IN ('standard', 'restricted')),
  lead_user_id        uuid,                                -- denormalised from mat_team_member (one accountable owner)
  intake_id           uuid,                                -- → int_request (soft): provenance (FR-008)
  opened_at           timestamptz NOT NULL DEFAULT now(),
  completed_at        timestamptz,
  completion_result   text,                                -- result of the legal work (step 1 of close)
  closed_at           timestamptz,
  outcome             text,                                -- cfg_code 'matter_outcome'
  closure_reason      text,                                -- cfg_code 'closure_reason'
  reopened_count      smallint    NOT NULL DEFAULT 0,
  readiness_score     numeric(5,2) CHECK (readiness_score BETWEEN 0 AND 100),
  readiness_breakdown jsonb,                               -- transparent components (FR-031); not likelihood of success
  readiness_at        timestamptz,
  next_date           timestamptz,                         -- denormalised from cal_event for lists and boards
  issue_tags          text[]      NOT NULL DEFAULT '{}',
  attrs               jsonb       NOT NULL DEFAULT '{}',   -- practice-area-specific mandatory fields
  search_tsv          tsvector GENERATED ALWAYS AS (
                        to_tsvector('simple', coalesce(matter_no, '') || ' ' || coalesce(title, '') || ' ' ||
                                              coalesce(case_ref, '') || ' ' || coalesce(forum, ''))) STORED,
  legal_hold          boolean     NOT NULL DEFAULT false,
  retention_until     date,
  created_at          timestamptz NOT NULL DEFAULT now(),
  created_by          uuid,
  updated_at          timestamptz NOT NULL DEFAULT now(),
  updated_by          uuid,
  row_version         integer     NOT NULL DEFAULT 1,
  archived_at         timestamptz,
  archived_by         uuid,
  archive_reason      text,
  CHECK (sub_status IS NULL OR stage IN ('preparation', 'active')),
  CHECK (stage NOT IN ('completed', 'closed') OR completed_at IS NOT NULL),
  CHECK (stage <> 'closed' OR (closed_at IS NOT NULL AND outcome IS NOT NULL))
) WITH (fillfactor = 90);                                  -- frequent updates: HOT-friendly
CREATE INDEX ix_mat_matter_client   ON mat_matter (client_id);
CREATE INDEX ix_mat_matter_lead     ON mat_matter (lead_user_id, stage) WHERE archived_at IS NULL;
CREATE INDEX ix_mat_matter_stage    ON mat_matter (stage, sub_status, priority) WHERE archived_at IS NULL;
CREATE INDEX ix_mat_matter_practice ON mat_matter (practice_area_id, stage);
CREATE INDEX ix_mat_matter_unassigned ON mat_matter (opened_at) WHERE lead_user_id IS NULL AND stage NOT IN ('closed', 'cancelled');
CREATE INDEX ix_mat_matter_next     ON mat_matter (next_date) WHERE stage NOT IN ('closed', 'cancelled');
CREATE INDEX ix_mat_matter_search   ON mat_matter USING gin (search_tsv);
CREATE INDEX ix_mat_matter_tags     ON mat_matter USING gin (issue_tags);
SELECT sys_attach_std_triggers('mat_matter');

-- Every stage / sub-status change with reason (FR-014). Append-only.
CREATE TABLE mat_status_history (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id      uuid        NOT NULL REFERENCES mat_matter (id),
  from_stage     text,
  from_sub       text,
  to_stage       text        NOT NULL,
  to_sub         text,
  reason         text        NOT NULL,
  changed_by     uuid        NOT NULL,
  changed_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_mat_status_history ON mat_status_history (matter_id, changed_at);
SELECT sys_make_append_only('mat_status_history');

-- Parties: client, counterparty / opposing party, other (FAQ Q23).
CREATE TABLE mat_party (
  id           uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id    uuid        NOT NULL REFERENCES mat_matter (id),
  party_role   text        NOT NULL,                       -- cfg_code 'party_role'
  client_id    uuid,                                       -- → crm_client (soft) when the party is a client (conflict checks later)
  name         text        NOT NULL,
  details      jsonb       NOT NULL DEFAULT '{}',          -- counsel, address, registration
  relationship text,
  created_at   timestamptz NOT NULL DEFAULT now(),
  created_by   uuid,
  removed_at   timestamptz,
  removed_by   uuid
);
CREATE INDEX ix_mat_party_matter ON mat_party (matter_id);
CREATE INDEX ix_mat_party_name_trgm ON mat_party USING gin (lower(name) gin_trgm_ops);  -- future conflict check (TD-14)

-- Team and involvement history (FR-021, FR-056, FR-059). Never updated except
-- to end a period; a role change ends one row and starts another.
CREATE TABLE mat_team_member (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id         uuid        NOT NULL REFERENCES mat_matter (id),
  user_id           uuid        NOT NULL,                  -- → iam_user (soft)
  role              text        NOT NULL CHECK (role IN ('lead', 'support', 'external_specialist')),
  started_at        timestamptz NOT NULL DEFAULT now(),
  ended_at          timestamptz,
  assignment_reason text        NOT NULL,                  -- auto text at intake: "AI suggested …" / "added by you"
  reason_source     text        NOT NULL CHECK (reason_source IN ('intake_ai_suggested', 'intake_added', 'assign',
                                                                  'reassign', 'rebalance', 'deactivation')),
  recommendation_id uuid,                                  -- → ai_recommendation (soft)
  assigned_by       uuid        NOT NULL,
  ended_by          uuid,
  end_reason        text,
  CHECK (ended_at IS NULL OR (ended_at >= started_at AND end_reason IS NOT NULL))
);
CREATE UNIQUE INDEX ux_mat_team_one_lead ON mat_team_member (matter_id) WHERE role = 'lead' AND ended_at IS NULL;
CREATE UNIQUE INDEX ux_mat_team_active   ON mat_team_member (matter_id, user_id) WHERE ended_at IS NULL;
CREATE INDEX ix_mat_team_user ON mat_team_member (user_id) WHERE ended_at IS NULL;

-- Key dates (FR-012, FR-117: key date changes are audited).
CREATE TABLE mat_key_date (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id   uuid        NOT NULL REFERENCES mat_matter (id),
  date_type   text        NOT NULL,                        -- 'limitation', 'filing', 'reply_due', 'key_date'
  date_value  date        NOT NULL,
  note        text,
  created_at  timestamptz NOT NULL DEFAULT now(),
  created_by  uuid,
  updated_at  timestamptz NOT NULL DEFAULT now(),
  updated_by  uuid,
  row_version integer     NOT NULL DEFAULT 1,
  archived_at timestamptz
);
CREATE INDEX ix_mat_key_date ON mat_key_date (matter_id, date_value);
CREATE INDEX ix_mat_key_date_upcoming ON mat_key_date (date_value) WHERE archived_at IS NULL;
CREATE TRIGGER trg_touch BEFORE UPDATE ON mat_key_date FOR EACH ROW EXECUTE FUNCTION sys_touch();
