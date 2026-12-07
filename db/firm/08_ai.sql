-- =============================================================================
-- FIRM DATABASE · 08 · AI intelligence, assessment and suggestions (module M3)
-- "AI prepares, lawyer decides." AI output is stored separately from the
-- human-edited / approved text (FR-036) and never reaches a client without an
-- approval recorded here or in ptl_client_update.
-- Requirements: FR-026..038, FR-052, FR-058, AI-001..012, DATA-008, NFR-003,
-- ERR-005, ERR-006.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- Every asynchronous AI / OCR / transcription / indexing run (NFR-003).
CREATE TABLE ai_job (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  job_type        VARCHAR(64)  NOT NULL CHECK (job_type IN ('intake_extract', 'transcribe', 'ocr', 'classify',
                                                            'similar_search', 'assessment', 'missing_check', 'readiness',
                                                            'team_recommendation', 'rebalance', 'next_step_draft',
                                                            'client_summary', 'reindex')),
  context_type    VARCHAR(64)  NOT NULL,
  context_id      BINARY(16)   NOT NULL,
  matter_id       BINARY(16),                                   -- → mat_matter (soft)
  requested_by    BINARY(16),                                   -- AI only reads what this user may open (AI-001)
  status          VARCHAR(64)  NOT NULL DEFAULT 'queued'
                   CHECK (status IN ('queued', 'running', 'succeeded', 'needs_clarification', 'failed', 'cancelled')),
  params          JSON         NOT NULL DEFAULT (JSON_OBJECT()),      -- headings, instructions, detail, language
  model_provider  VARCHAR(255),                                   -- AI-008
  model_name      VARCHAR(300),
  model_version   VARCHAR(255),
  prompt_version  TEXT,
  tokens_in       INTEGER,
  tokens_out      INTEGER,
  credits_used     DECIMAL(10,3),                          -- usage total sent to the control plane as an aggregate
  attempt         SMALLINT     NOT NULL DEFAULT 1,
  idempotency_key VARCHAR(255) UNIQUE,
  queued_at       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  started_at      DATETIME(6),
  finished_at     DATETIME(6),
  error_code      VARCHAR(64),
  error_message   TEXT,                                           -- safe message only, no document text
  clarification   JSON,                                  -- missing sources and questions (AI-005, ERR-006)
  created_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);
CREATE INDEX ix_ai_job_context ON ai_job (context_type, context_id, created_at DESC);
CREATE INDEX ix_ai_job_user    ON ai_job (requested_by, created_at DESC);
CREATE INDEX ix_ai_job_active  ON ai_job (status, queued_at);   -- worker queue

-- Sources the job was allowed to read. Restricted items the user could not
-- open are counted, not named (included = false, source_id null).
CREATE TABLE ai_job_source (
  id              BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  job_id          BINARY(16)    NOT NULL,
  source_type     VARCHAR(64)   NOT NULL CHECK (source_type IN ('document', 'note', 'intake', 'knowledge_item',
                                                         'assessment_version', 'external')),
  source_id       BINARY(16),
  version_id      BINARY(16),
  included        BOOLEAN       NOT NULL DEFAULT true,
  excluded_reason VARCHAR(1000) CHECK (excluded_reason IN ('restricted', 'not_selected', 'unsupported', 'quarantined')),
  CHECK (included OR excluded_reason IS NOT NULL),
  FOREIGN KEY (job_id) REFERENCES ai_job (id)
);
CREATE INDEX ix_ai_job_source_job ON ai_job_source (job_id);

-- Assessment (case brief): one per matter and format.
CREATE TABLE ai_assessment (
  id                 BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id          BINARY(16)  NOT NULL,                 -- → mat_matter (soft)
  format             VARCHAR(64) NOT NULL CHECK (format IN ('internal_brief', 'court_draft', 'client_summary')),
  current_version_id BINARY(16),
  created_at         DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by         BINARY(16),
  UNIQUE (matter_id, format)
);

CREATE TABLE ai_assessment_version (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  assessment_id    BINARY(16)    NOT NULL,
  version_no       INTEGER       NOT NULL,
  status           VARCHAR(64)   NOT NULL DEFAULT 'generating'
                   CHECK (status IN ('generating', 'draft', 'needs_clarification', 'reviewed_edited',
                                     'approved', 'rejected', 'superseded')),
  job_id           BINARY(16),
  based_on_id      BINARY(16),  -- court draft / client summary derive from the internal brief
  ai_content       JSON,                                  -- sections as generated; never edited
  human_content    JSON,                                  -- lawyer edits, stored separately (FR-036)
  instructions     TEXT,
  sources          JSON          NOT NULL DEFAULT (JSON_ARRAY()),      -- snapshot of cited sources (FR-037, AI-003)
  confidence       JSON,                                  -- operational signal only (AI-009)
  missing_info     JSON,
  risk_signals     JSON,
  reviewer_id      BINARY(16),
  reviewed_at      DATETIME(6),
  approved_by      BINARY(16),
  approved_at      DATETIME(6),
  approval_comment TEXT,
  rejected_reason  VARCHAR(1000),
  feedback         TEXT,
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  UNIQUE (assessment_id, version_no),
  CHECK (status <> 'approved' OR (approved_by IS NOT NULL AND approved_at IS NOT NULL)),
  CHECK (status <> 'rejected' OR rejected_reason IS NOT NULL),
  -- "Associates cannot approve their own work" is a permission rule (ai.approve scope),
  -- enforced in the API, because lead counsel may approve a draft they generated.
  FOREIGN KEY (assessment_id) REFERENCES ai_assessment (id),
  FOREIGN KEY (job_id) REFERENCES ai_job (id),
  FOREIGN KEY (based_on_id) REFERENCES ai_assessment_version (id)
);
CREATE INDEX ix_ai_assessment_version ON ai_assessment_version (assessment_id, version_no DESC);
CREATE TRIGGER ai_assessment_version_no_delete BEFORE DELETE ON ai_assessment_version FOR EACH ROW CALL sys_forbid_delete('ai_assessment_version');
CREATE UNIQUE INDEX ux_ai_assessment_version_parent ON ai_assessment_version (assessment_id, id);

-- FR-036 / AI-007: the AI text is written once and never edited (lawyer edits go
-- to human_content). A decided version (approved / rejected / superseded) is
-- frozen; the only later change allowed is approved / rejected → superseded.
DELIMITER $$
CREATE TRIGGER ai_assessment_version_guard BEFORE UPDATE ON ai_assessment_version FOR EACH ROW
BEGIN
  IF OLD.ai_content IS NOT NULL AND NOT (NEW.ai_content <=> OLD.ai_content) THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'AI output is kept as generated; put edits in human_content';
  END IF;
  IF OLD.status IN ('approved', 'rejected', 'superseded') THEN
    IF NOT (OLD.status IN ('approved', 'rejected') AND NEW.status = 'superseded') THEN
      SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'A decided assessment version cannot change; create a new version';
    END IF;
    IF NOT (NEW.human_content <=> OLD.human_content AND NEW.approved_by <=> OLD.approved_by
            AND NEW.approved_at <=> OLD.approved_at AND NEW.sources <=> OLD.sources
            AND NEW.instructions <=> OLD.instructions AND NEW.rejected_reason <=> OLD.rejected_reason) THEN
      SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'A decided assessment version cannot change; create a new version';
    END IF;
  END IF;
END$$
DELIMITER ;

-- The current version must belong to this assessment.
ALTER TABLE ai_assessment
  ADD CONSTRAINT fk_ai_assessment_current FOREIGN KEY (id, current_version_id) REFERENCES ai_assessment_version (assessment_id, id);

-- AI-derived field values stay apart from canonical fields until accepted
-- (DATA-008). Used by intake step 2 (suggested fields with confidence circle).
CREATE TABLE field_suggestion (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  context_type    VARCHAR(64)  NOT NULL,                    -- 'intake', 'matter', 'document'
  context_id      BINARY(16)   NOT NULL,
  field_key       VARCHAR(255) NOT NULL,                    -- 'matter_type', 'practice_area', 'urgency', 'client_match'
  suggested_value JSON         NOT NULL,
  confidence      DECIMAL(4,3) CHECK (confidence BETWEEN 0 AND 1),
  confidence_band VARCHAR(255) CHECK (confidence_band IN ('high', 'medium', 'low')),
  rationale       TEXT,
  job_id          BINARY(16),
  status          VARCHAR(64)  NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'edited', 'rejected')),
  final_value     JSON,
  decided_by      BINARY(16),
  decided_at      DATETIME(6),
  created_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (job_id) REFERENCES ai_job (id)
);
CREATE INDEX ix_field_suggestion_ctx ON field_suggestion (context_type, context_id, field_key);

-- Similar past matters: firm archive and published judgments from licensed
-- third-party databases (shown on intake step 2 and the assessment).
CREATE TABLE ai_similar_result (
  id                BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  context_type      VARCHAR(64)  NOT NULL,
  context_id        BINARY(16)   NOT NULL,
  job_id            BINARY(16),
  source_kind       VARCHAR(64)  NOT NULL CHECK (source_kind IN ('firm_archive', 'external')),
  source_name       VARCHAR(300) NOT NULL,                  -- 'Firm archive', 'Manupatra', 'BD Law Services', ...
  knowledge_item_id BINARY(16),                                  -- → kn_item (soft) for firm archive
  external_ref      VARCHAR(255),                                  -- citation for published judgments
  title             VARCHAR(300) NOT NULL,
  outcome           VARCHAR(64),
  similarity        DECIMAL(4,3) CHECK (similarity BETWEEN 0 AND 1),   -- retrieval signal, not legal certainty (FR-048)
  rationale         JSON,                                 -- why it matched, issues, laws
  rank_no           SMALLINT,
  used_as_reference BOOLEAN      NOT NULL DEFAULT false,
  used_by           BINARY(16),
  used_at           DATETIME(6),
  created_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CHECK (knowledge_item_id IS NOT NULL OR external_ref IS NOT NULL),
  FOREIGN KEY (job_id) REFERENCES ai_job (id)
);
CREATE INDEX ix_ai_similar_ctx ON ai_similar_result (context_type, context_id, rank_no);

-- Team and rebalance recommendations. AI never assigns (FR-058): a decision
-- row is required before any mat_team_member change that cites it.
CREATE TABLE ai_recommendation (
  id                  BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  recommendation_type VARCHAR(64)   NOT NULL CHECK (recommendation_type IN ('team', 'rebalance')),
  context_type        VARCHAR(64)   NOT NULL,                -- 'intake', 'matter', 'user'
  context_id          BINARY(16)    NOT NULL,
  job_id              BINARY(16),
  payload             JSON          NOT NULL,                -- ranked people with reasons and capacity before → after
  status              VARCHAR(64)   NOT NULL DEFAULT 'proposed'
                      CHECK (status IN ('proposed', 'accepted', 'modified', 'rejected', 'expired')),
  decided_by          BINARY(16),
  decided_at          DATETIME(6),
  decision_reason     VARCHAR(1000),
  created_at          DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CHECK (status IN ('proposed', 'expired') OR decided_by IS NOT NULL),
  CHECK (status <> 'rejected' OR decision_reason IS NOT NULL),
  FOREIGN KEY (job_id) REFERENCES ai_job (id)
);
CREATE INDEX ix_ai_recommendation_ctx ON ai_recommendation (context_type, context_id, created_at DESC);

-- Evaluation feedback on any AI output (FR-035, AI-011).
CREATE TABLE ai_feedback (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  target_type VARCHAR(64)  NOT NULL,                        -- 'assessment_version', 'field_suggestion', 'similar_result'
  target_id   BINARY(16)   NOT NULL,
  rating      SMALLINT     CHECK (rating BETWEEN 1 AND 5),
  labels      JSON           ,                                      -- 'ungrounded', 'missing_source', 'privacy_leak'
  comment     TEXT,
  created_by  BINARY(16)   NOT NULL,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
);
CREATE INDEX ix_ai_feedback_target ON ai_feedback (target_type, target_id);
