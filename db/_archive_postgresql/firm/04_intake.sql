-- =============================================================================
-- FIRM SCHEMA · 04 · Intake (module M1) — the 4-step journey (Dec 2026)
--   1 Source and documents → 2 Automation suggestion → 3 Assign team →
--   4 Complete details and verify → Create matter
-- No WhatsApp or mailbox connection: sources are uploaded screenshots and
-- pasted text. Originals are kept unchanged; AI-read text is editable.
-- Requirements: FR-004..011, FR-116 (OPEN), DATA-007, DATA-008, ERR-007.
-- Draft matter fields live in int_request.draft (jsonb) because they change
-- most often while requirements settle; only Create matter writes canonical
-- columns in mat_matter.
-- =============================================================================

CREATE TABLE int_request (
  id                 uuid        PRIMARY KEY DEFAULT uuidv7(),
  intake_no          text        NOT NULL UNIQUE,          -- INT-2026-0388
  status             text        NOT NULL DEFAULT 'draft'
                     CHECK (status IN ('draft', 'suggested', 'team_assigned', 'verifying', 'converted', 'rejected')),
  current_step       smallint    NOT NULL DEFAULT 1 CHECK (current_step BETWEEN 1 AND 4),
  channel            text        NOT NULL DEFAULT 'staff_capture'
                     CHECK (channel IN ('staff_capture', 'client_portal')),   -- portal requests arrive by themselves
  source_types       text[]      NOT NULL,                 -- multi-select: whatsapp, email, phone, meeting, letter, walk_in, other
  client_id          uuid,                                 -- → crm_client (soft) once matched
  client_name_raw    text        NOT NULL,                 -- as typed in step 1
  matter_type_id     uuid,                                 -- → cfg_matter_type; optional until step 4
  request_html       text        NOT NULL,                 -- rich text, as typed or pasted
  request_text       text,                                 -- plain text for search and AI
  draft              jsonb       NOT NULL DEFAULT '{}',    -- title, practice area, urgency, forum, opposing party, key date, summary
  received_at        timestamptz NOT NULL DEFAULT now(),
  captured_by        uuid,
  matter_id          uuid,                                 -- → mat_matter (soft) after conversion
  converted_at       timestamptz,
  converted_by       uuid,
  rejected_reason    text,                                 -- cfg_code 'intake_reject_reason'
  rejected_note      text,
  rejected_at        timestamptz,
  rejected_by        uuid,
  search_tsv         tsvector GENERATED ALWAYS AS (
                       to_tsvector('simple', coalesce(intake_no, '') || ' ' || coalesce(client_name_raw, '') || ' ' ||
                                             coalesce(request_text, ''))) STORED,
  created_at         timestamptz NOT NULL DEFAULT now(),
  created_by         uuid,
  updated_at         timestamptz NOT NULL DEFAULT now(),
  updated_by         uuid,
  row_version        integer     NOT NULL DEFAULT 1,
  archived_at        timestamptz,
  archived_by        uuid,
  archive_reason     text,
  CHECK (cardinality(source_types) >= 1),
  CHECK (status <> 'converted' OR (matter_id IS NOT NULL AND converted_at IS NOT NULL)),
  CHECK (status <> 'rejected'  OR (rejected_reason IS NOT NULL AND rejected_at IS NOT NULL))
);
CREATE INDEX ix_int_request_queue  ON int_request (status, received_at DESC) WHERE archived_at IS NULL;
CREATE INDEX ix_int_request_client ON int_request (client_id) WHERE client_id IS NOT NULL;
CREATE INDEX ix_int_request_search ON int_request USING gin (search_tsv);
SELECT sys_attach_std_triggers('int_request');

-- Each captured source: original kept unchanged (DATA-007), extracted text editable (FR-010).
CREATE TABLE int_source (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),
  intake_id         uuid        NOT NULL REFERENCES int_request (id),
  source_kind       text        NOT NULL CHECK (source_kind IN ('whatsapp_screenshot', 'pasted_email', 'client_portal',
                                                                'voice_note', 'manual', 'document_upload', 'letter')),
  document_id       uuid,                                  -- → doc_document (soft): the original file
  original_text     text,                                  -- pasted text exactly as pasted; never updated
  extracted_text    text,                                  -- AI/OCR/transcript, editable
  extraction_job_id uuid,                                  -- → ai_job (soft)
  edited_by         uuid,
  edited_at         timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now(),
  created_by        uuid,
  CHECK (document_id IS NOT NULL OR original_text IS NOT NULL)
);
CREATE INDEX ix_int_source_intake ON int_source (intake_id);

-- Guard: original_text can never change after insert.
CREATE FUNCTION int_source_keep_original() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.original_text IS DISTINCT FROM OLD.original_text OR NEW.document_id IS DISTINCT FROM OLD.document_id THEN
    RAISE EXCEPTION 'The original intake source is kept unchanged; edit extracted_text instead';
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER trg_int_source_original BEFORE UPDATE ON int_source
  FOR EACH ROW EXECUTE FUNCTION int_source_keep_original();

-- Suggested issues and laws: checklists, ticked by default; only ticked go to the matter.
CREATE TABLE int_issue_item (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  intake_id   uuid        NOT NULL REFERENCES int_request (id),
  kind        text        NOT NULL CHECK (kind IN ('issue', 'law')),
  text        text        NOT NULL,
  origin      text        NOT NULL CHECK (origin IN ('ai', 'staff')),
  is_selected boolean     NOT NULL DEFAULT true,
  sort        smallint    NOT NULL DEFAULT 0,
  created_at  timestamptz NOT NULL DEFAULT now(),
  created_by  uuid
);
CREATE INDEX ix_int_issue_intake ON int_issue_item (intake_id, kind, sort);

-- Required documents for the matter type, matched to uploads. Missing items
-- carry over to the matter as doc_requirement rows (request list).
CREATE TABLE int_required_doc (
  id                  uuid        PRIMARY KEY DEFAULT uuidv7(),
  intake_id           uuid        NOT NULL REFERENCES int_request (id),
  name                text        NOT NULL,
  document_type       text,                               -- cfg_code 'document_type'
  origin              text        NOT NULL CHECK (origin IN ('checklist', 'staff')),
  template_version_id uuid,                               -- → tpl_template_version (soft)
  status              text        NOT NULL DEFAULT 'missing' CHECK (status IN ('received', 'missing', 'removed')),
  matched_document_id uuid,                               -- → doc_document (soft)
  match_origin        text        CHECK (match_origin IN ('auto', 'staff')),
  sort                smallint    NOT NULL DEFAULT 0,
  created_at          timestamptz NOT NULL DEFAULT now(),
  updated_at          timestamptz NOT NULL DEFAULT now(),
  updated_by          uuid,
  row_version         integer     NOT NULL DEFAULT 1,
  CHECK (status <> 'received' OR matched_document_id IS NOT NULL)
);
CREATE INDEX ix_int_required_doc_intake ON int_required_doc (intake_id, sort);
CREATE TRIGGER trg_touch BEFORE UPDATE ON int_required_doc FOR EACH ROW EXECUTE FUNCTION sys_touch();

-- Step 3 proposed team. Exactly one Lead before conversion (checked by the app
-- at Create matter; the unique index prevents two Leads).
CREATE TABLE int_team_member (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  intake_id      uuid        NOT NULL REFERENCES int_request (id),
  user_id        uuid        NOT NULL,                     -- → iam_user (soft)
  role           text        NOT NULL CHECK (role IN ('lead', 'support')),
  origin         text        NOT NULL CHECK (origin IN ('ai_suggested', 'added_by_user')),
  recommendation_id uuid,                                  -- → ai_recommendation (soft)
  suggestion_rank smallint,
  why            jsonb,                                    -- expertise, similar matters, familiarity, workload
  capacity_before numeric(5,1),
  capacity_after  numeric(5,1),
  created_at     timestamptz NOT NULL DEFAULT now(),
  created_by     uuid,
  UNIQUE (intake_id, user_id)
);
CREATE UNIQUE INDEX ux_int_team_one_lead ON int_team_member (intake_id) WHERE role = 'lead';
