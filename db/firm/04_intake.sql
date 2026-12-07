-- =============================================================================
-- FIRM DATABASE · 04 · Intake (module M1) — the 4-step journey (Dec 2026)
--   1 Source and documents → 2 Automation suggestion → 3 Assign team →
--   4 Complete details and verify → Create matter
-- No WhatsApp or mailbox connection: sources are uploaded screenshots and
-- pasted text. Originals are kept unchanged; AI-read text is editable.
-- Requirements: FR-004..011, FR-116 (OPEN), DATA-007, DATA-008, ERR-007.
-- Draft matter fields live in int_request.draft (JSON) because they change
-- most often while requirements settle; only Create matter writes canonical
-- columns in mat_matter.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE int_request (
  id              BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  intake_no       VARCHAR(64)   NOT NULL UNIQUE,          -- INT-2026-0388
  status          VARCHAR(64)   NOT NULL DEFAULT 'draft'
                     CHECK (status IN ('draft', 'suggested', 'team_assigned', 'verifying', 'converted', 'rejected')),
  channel         VARCHAR(64)   NOT NULL DEFAULT 'staff_capture'
                     CHECK (channel IN ('staff_capture', 'client_portal')),   -- portal requests arrive by themselves
  source_types    JSON                  NOT NULL,                 -- multi-select: whatsapp, email, phone, meeting, letter, walk_in, other
  client_id       BINARY(16),                                 -- → crm_client (soft) once matched
  client_name_raw VARCHAR(255)  NOT NULL,                 -- as typed in step 1
  matter_type_id  BINARY(16),                                 -- → cfg_matter_type; optional until step 4
  request_html    MEDIUMTEXT    NOT NULL,                 -- rich text, as typed or pasted (a pasted email can be long)
  request_text    TEXT,                                 -- plain text for search and AI
  draft           JSON          NOT NULL DEFAULT (JSON_OBJECT()),    -- title, practice area, urgency, forum, opposing party, key date, summary
  received_at     DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  captured_by     BINARY(16),
  matter_id       BINARY(16),                                 -- → mat_matter (soft) after conversion
  converted_at    DATETIME(6),
  converted_by    BINARY(16),
  rejected_reason VARCHAR(1000),                                 -- cfg_code 'intake_reject_reason'
  rejected_note   TEXT,
  rejected_at     DATETIME(6),
  rejected_by     BINARY(16),
  created_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by      BINARY(16),
  updated_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by      BINARY(16),
  row_version     INTEGER       NOT NULL DEFAULT 1,
  archived_at     DATETIME(6),
  archived_by     BINARY(16),
  archive_reason  VARCHAR(1000),
  -- The step follows from the status (one owner of the fact): 1 Source, 2 Suggestion, 3 Team, 4 Verify.
  current_step    TINYINT       AS (CASE status WHEN 'draft' THEN 1 WHEN 'suggested' THEN 2
                                                WHEN 'team_assigned' THEN 3 ELSE 4 END) VIRTUAL,
  CHECK (JSON_TYPE(source_types) = 'ARRAY' AND JSON_LENGTH(source_types) >= 1),
  CHECK (status <> 'converted' OR (matter_id IS NOT NULL AND converted_at IS NOT NULL)),
  CHECK (status <> 'rejected'  OR (rejected_reason IS NOT NULL AND rejected_at IS NOT NULL))
);
CREATE INDEX ix_int_request_queue  ON int_request (status, received_at DESC);
CREATE INDEX ix_int_request_client ON int_request (client_id);
CREATE FULLTEXT INDEX ft_int_request ON int_request (intake_no, client_name_raw, request_text);
CREATE TRIGGER int_request_no_delete BEFORE DELETE ON int_request FOR EACH ROW CALL sys_forbid_delete('int_request');

-- Each captured source: original kept unchanged (DATA-007), extracted text editable (FR-010).
CREATE TABLE int_source (
  id                BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  intake_id         BINARY(16)  NOT NULL,
  source_kind       VARCHAR(64) NOT NULL CHECK (source_kind IN ('whatsapp_screenshot', 'pasted_email', 'client_portal',
                                                                'voice_note', 'manual', 'document_upload', 'letter')),
  document_id       BINARY(16),                                  -- → doc_document (soft): the original file
  source_ref        VARCHAR(500),                                -- source identifier as received: message id, sender + time,
                                                                 -- letter ref (FR-009); also the duplicate key (FAQ Q37, ERR-007)
  original_text     TEXT,                                  -- pasted text exactly as pasted; never updated
  extracted_text    TEXT,                                  -- AI/OCR/transcript, editable
  extraction_job_id BINARY(16),                                  -- → ai_job (soft)
  edited_by         BINARY(16),
  edited_at         DATETIME(6),
  created_at        DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16),
  CHECK (document_id IS NOT NULL OR original_text IS NOT NULL),
  FOREIGN KEY (intake_id) REFERENCES int_request (id)
);
CREATE INDEX ix_int_source_intake ON int_source (intake_id);
CREATE INDEX ix_int_source_ref    ON int_source (source_kind, source_ref);

-- Guard: original_text and the original file can never change after insert.
DELIMITER $$
CREATE TRIGGER int_source_keep_original BEFORE UPDATE ON int_source FOR EACH ROW
BEGIN
  IF NOT (NEW.original_text <=> OLD.original_text) OR NOT (NEW.document_id <=> OLD.document_id)
     OR NOT (NEW.source_kind <=> OLD.source_kind)
     OR (OLD.source_ref IS NOT NULL AND NOT (NEW.source_ref <=> OLD.source_ref)) THEN   -- a missing ref may be added once
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'The original intake source is kept unchanged; edit extracted_text instead';
  END IF;
END$$
DELIMITER ;

-- Suggested issues and laws: checklists, ticked by default; only ticked go to the matter.
CREATE TABLE int_issue_item (
  id          BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  intake_id   BINARY(16)  NOT NULL,
  kind        VARCHAR(64) NOT NULL CHECK (kind IN ('issue', 'law')),
  text        TEXT        NOT NULL,
  origin      VARCHAR(64) NOT NULL CHECK (origin IN ('ai', 'staff')),
  is_selected BOOLEAN     NOT NULL DEFAULT true,
  sort        SMALLINT    NOT NULL DEFAULT 0,
  created_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16),
  FOREIGN KEY (intake_id) REFERENCES int_request (id)
);
CREATE INDEX ix_int_issue_intake ON int_issue_item (intake_id, kind, sort);

-- Required documents for the matter type, matched to uploads. Missing items
-- carry over to the matter as doc_requirement rows (request list).
CREATE TABLE int_required_doc (
  id                  BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  intake_id           BINARY(16)   NOT NULL,
  name                VARCHAR(300) NOT NULL,
  document_type       VARCHAR(64),                               -- cfg_code 'document_type'
  origin              VARCHAR(64)  NOT NULL CHECK (origin IN ('checklist', 'staff')),
  template_version_id BINARY(16),                               -- → tpl_template_version (soft)
  status              VARCHAR(64)  NOT NULL DEFAULT 'missing' CHECK (status IN ('received', 'missing', 'removed')),
  matched_document_id BINARY(16),                               -- → doc_document (soft)
  match_origin        VARCHAR(255) CHECK (match_origin IN ('auto', 'staff')),
  sort                SMALLINT     NOT NULL DEFAULT 0,
  created_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by          BINARY(16),
  row_version         INTEGER      NOT NULL DEFAULT 1,
  CHECK (status <> 'received' OR matched_document_id IS NOT NULL),
  FOREIGN KEY (intake_id) REFERENCES int_request (id)
);
CREATE INDEX ix_int_required_doc_intake ON int_required_doc (intake_id, sort);

-- Step 3 proposed team. Exactly one Lead before conversion (checked by the app
-- at Create matter; the unique index prevents two Leads).
CREATE TABLE int_team_member (
  id                BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  intake_id         BINARY(16)  NOT NULL,
  user_id           BINARY(16)  NOT NULL,                     -- → iam_user (soft)
  role              VARCHAR(64) NOT NULL CHECK (role IN ('lead', 'support')),
  origin            VARCHAR(64) NOT NULL CHECK (origin IN ('ai_suggested', 'added_by_user')),
  recommendation_id BINARY(16),                                  -- → ai_recommendation (soft)
  suggestion_rank   SMALLINT,
  why               JSON,                                    -- expertise, similar matters, familiarity, workload
  capacity_before DECIMAL(5,1),
  capacity_after  DECIMAL(5,1),
  created_at        DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16),
  removed_at        DATETIME(6),                                 -- taken off the proposal at step 3 (kept on record)
  removed_by        BINARY(16),
  live_key          TINYINT     AS (IF(removed_at IS NULL, 1, NULL)) VIRTUAL,
  lead_key          TINYINT     AS (IF(role = 'lead' AND removed_at IS NULL, 1, NULL)) VIRTUAL,
  FOREIGN KEY (intake_id) REFERENCES int_request (id)
);
CREATE UNIQUE INDEX ux_int_team_member   ON int_team_member (intake_id, user_id, live_key);   -- once per proposal
CREATE UNIQUE INDEX ux_int_team_one_lead ON int_team_member (intake_id, lead_key);            -- at most one Lead
