-- =============================================================================
-- FIRM SCHEMA · 08 · AI intelligence, assessment and suggestions (module M3)
-- "AI prepares, lawyer decides." AI output is stored separately from the
-- human-edited / approved text (FR-036) and never reaches a client without an
-- approval recorded here or in ptl_client_update.
-- Requirements: FR-026..038, FR-052, FR-058, AI-001..012, DATA-008, NFR-003,
-- ERR-005, ERR-006.
-- =============================================================================

-- Every asynchronous AI / OCR / transcription / indexing run (NFR-003).
CREATE TABLE ai_job (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  job_type         text        NOT NULL CHECK (job_type IN ('intake_extract', 'transcribe', 'ocr', 'classify',
                                                            'similar_search', 'assessment', 'missing_check', 'readiness',
                                                            'team_recommendation', 'rebalance', 'next_step_draft',
                                                            'client_summary', 'reindex')),
  context_type     text        NOT NULL,
  context_id       uuid        NOT NULL,
  matter_id        uuid,                                   -- → mat_matter (soft)
  requested_by     uuid,                                   -- AI only reads what this user may open (AI-001)
  status           text        NOT NULL DEFAULT 'queued'
                   CHECK (status IN ('queued', 'running', 'succeeded', 'needs_clarification', 'failed', 'cancelled')),
  params           jsonb       NOT NULL DEFAULT '{}',      -- headings, instructions, detail, language
  model_provider   text,                                   -- AI-008
  model_name       text,
  model_version    text,
  prompt_version   text,
  tokens_in        integer,
  tokens_out       integer,
  credits_used     numeric(10,3),                          -- usage total sent to the control plane as an aggregate
  attempt          smallint    NOT NULL DEFAULT 1,
  idempotency_key  text        UNIQUE,
  queued_at        timestamptz NOT NULL DEFAULT now(),
  started_at       timestamptz,
  finished_at      timestamptz,
  error_code       text,
  error_message    text,                                   -- safe message only, no document text
  clarification    jsonb,                                  -- missing sources and questions (AI-005, ERR-006)
  created_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_ai_job_context ON ai_job (context_type, context_id, created_at DESC);
CREATE INDEX ix_ai_job_user    ON ai_job (requested_by, created_at DESC);
CREATE INDEX ix_ai_job_active  ON ai_job (queued_at) WHERE status IN ('queued', 'running');

-- Sources the job was allowed to read. Restricted items the user could not
-- open are counted, not named (included = false, source_id null).
CREATE TABLE ai_job_source (
  id              uuid    PRIMARY KEY DEFAULT uuidv7(),
  job_id          uuid    NOT NULL REFERENCES ai_job (id),
  source_type     text    NOT NULL CHECK (source_type IN ('document', 'note', 'intake', 'knowledge_item',
                                                         'assessment_version', 'external')),
  source_id       uuid,
  version_id      uuid,
  included        boolean NOT NULL DEFAULT true,
  excluded_reason text    CHECK (excluded_reason IN ('restricted', 'not_selected', 'unsupported', 'quarantined')),
  CHECK (included OR excluded_reason IS NOT NULL)
);
CREATE INDEX ix_ai_job_source_job ON ai_job_source (job_id);

-- Assessment (case brief): one per matter and format.
CREATE TABLE ai_assessment (
  id                 uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id          uuid        NOT NULL,                 -- → mat_matter (soft)
  format             text        NOT NULL CHECK (format IN ('internal_brief', 'court_draft', 'client_summary')),
  current_version_id uuid,
  created_at         timestamptz NOT NULL DEFAULT now(),
  created_by         uuid,
  UNIQUE (matter_id, format)
);

CREATE TABLE ai_assessment_version (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  assessment_id    uuid        NOT NULL REFERENCES ai_assessment (id),
  version_no       integer     NOT NULL,
  status           text        NOT NULL DEFAULT 'generating'
                   CHECK (status IN ('generating', 'draft', 'needs_clarification', 'reviewed_edited',
                                     'approved', 'rejected', 'superseded')),
  job_id           uuid        REFERENCES ai_job (id),
  based_on_id      uuid        REFERENCES ai_assessment_version (id),  -- court draft / client summary derive from the internal brief
  ai_content       jsonb,                                  -- sections as generated; never edited
  human_content    jsonb,                                  -- lawyer edits, stored separately (FR-036)
  instructions     text,
  sources          jsonb       NOT NULL DEFAULT '[]',      -- snapshot of cited sources (FR-037, AI-003)
  confidence       jsonb,                                  -- operational signal only (AI-009)
  missing_info     jsonb,
  risk_signals     jsonb,
  reviewer_id      uuid,
  reviewed_at      timestamptz,
  approved_by      uuid,
  approved_at      timestamptz,
  approval_comment text,
  rejected_reason  text,
  feedback         text,
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  UNIQUE (assessment_id, version_no),
  CHECK (status <> 'approved' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
  CHECK (status <> 'rejected' OR rejected_reason IS NOT NULL)
  -- "Associates cannot approve their own work" is a permission rule (ai.approve scope),
  -- enforced in the API, because lead counsel may approve a draft they generated.
);
CREATE INDEX ix_ai_assessment_version ON ai_assessment_version (assessment_id, version_no DESC);
SELECT sys_attach_std_triggers('ai_assessment_version');

ALTER TABLE ai_assessment
  ADD CONSTRAINT fk_ai_assessment_current FOREIGN KEY (current_version_id) REFERENCES ai_assessment_version (id);

-- AI-derived field values stay apart from canonical fields until accepted
-- (DATA-008). Used by intake step 2 (suggested fields with confidence circle).
CREATE TABLE field_suggestion (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  context_type    text        NOT NULL,                    -- 'intake', 'matter', 'document'
  context_id      uuid        NOT NULL,
  field_key       text        NOT NULL,                    -- 'matter_type', 'practice_area', 'urgency', 'client_match'
  suggested_value jsonb       NOT NULL,
  confidence      numeric(4,3) CHECK (confidence BETWEEN 0 AND 1),
  confidence_band text        CHECK (confidence_band IN ('high', 'medium', 'low')),
  rationale       text,
  job_id          uuid        REFERENCES ai_job (id),
  status          text        NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'edited', 'rejected')),
  final_value     jsonb,
  decided_by      uuid,
  decided_at      timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_field_suggestion_ctx ON field_suggestion (context_type, context_id, field_key);

-- Similar past matters: firm archive and published judgments from licensed
-- third-party databases (shown on intake step 2 and the assessment).
CREATE TABLE ai_similar_result (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),
  context_type      text        NOT NULL,
  context_id        uuid        NOT NULL,
  job_id            uuid        REFERENCES ai_job (id),
  source_kind       text        NOT NULL CHECK (source_kind IN ('firm_archive', 'external')),
  source_name       text        NOT NULL,                  -- 'Firm archive', 'Manupatra', 'BD Law Services', ...
  knowledge_item_id uuid,                                  -- → kn_item (soft) for firm archive
  external_ref      text,                                  -- citation for published judgments
  title             text        NOT NULL,
  outcome           text,
  similarity        numeric(4,3) CHECK (similarity BETWEEN 0 AND 1),   -- retrieval signal, not legal certainty (FR-048)
  rationale         jsonb,                                 -- why it matched, issues, laws
  rank              smallint,
  used_as_reference boolean     NOT NULL DEFAULT false,
  used_by           uuid,
  used_at           timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  CHECK (knowledge_item_id IS NOT NULL OR external_ref IS NOT NULL)
);
CREATE INDEX ix_ai_similar_ctx ON ai_similar_result (context_type, context_id, rank);

-- Team and rebalance recommendations. AI never assigns (FR-058): a decision
-- row is required before any mat_team_member change that cites it.
CREATE TABLE ai_recommendation (
  id                  uuid        PRIMARY KEY DEFAULT uuidv7(),
  recommendation_type text        NOT NULL CHECK (recommendation_type IN ('team', 'rebalance')),
  context_type        text        NOT NULL,                -- 'intake', 'matter', 'user'
  context_id          uuid        NOT NULL,
  job_id              uuid        REFERENCES ai_job (id),
  payload             jsonb       NOT NULL,                -- ranked people with reasons and capacity before → after
  status              text        NOT NULL DEFAULT 'proposed'
                      CHECK (status IN ('proposed', 'accepted', 'modified', 'rejected', 'expired')),
  decided_by          uuid,
  decided_at          timestamptz,
  decision_reason     text,
  created_at          timestamptz NOT NULL DEFAULT now(),
  CHECK (status IN ('proposed', 'expired') OR decided_by IS NOT NULL),
  CHECK (status <> 'rejected' OR decision_reason IS NOT NULL)
);
CREATE INDEX ix_ai_recommendation_ctx ON ai_recommendation (context_type, context_id, created_at DESC);

-- Evaluation feedback on any AI output (FR-035, AI-011).
CREATE TABLE ai_feedback (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  target_type text        NOT NULL,                        -- 'assessment_version', 'field_suggestion', 'similar_result'
  target_id   uuid        NOT NULL,
  rating      smallint    CHECK (rating BETWEEN 1 AND 5),
  labels      text[],                                      -- 'ungrounded', 'missing_source', 'privacy_leak'
  comment     text,
  created_by  uuid        NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ix_ai_feedback_target ON ai_feedback (target_type, target_id);
