-- =============================================================================
-- FIRM SCHEMA · 07 · Documents, versions and evidence (shared capability)
-- The database holds metadata and access context only; binaries live in the
-- firm's private object storage bucket, encrypted with the firm's key (FR-107).
-- Visibility uses exactly three values: internal, client_visible, restricted.
-- Requirements: FR-018, FR-065, FR-071, FR-107..111, FR-122, DATA-006, DATA-007,
-- ERR-003, ERR-007, FAQ Q51..Q60.
-- =============================================================================

CREATE TABLE doc_document (
  id                 uuid        PRIMARY KEY DEFAULT uuidv7(),
  title              text        NOT NULL,                 -- display name; original filename is on the version
  document_type      text,                                 -- cfg_code 'document_type'
  context_type       text        NOT NULL,                 -- 'matter', 'intake', 'client', 'obligation', 'client_action', 'template'
  context_id         uuid        NOT NULL,
  matter_id          uuid,                                 -- → mat_matter (soft), denormalised for ACL and search
  client_id          uuid,                                 -- → crm_client (soft)
  visibility         text        NOT NULL DEFAULT 'internal'
                     CHECK (visibility IN ('internal', 'client_visible', 'restricted')),
  status             text        NOT NULL DEFAULT 'received'
                     CHECK (status IN ('requested', 'received', 'scanning', 'quarantined', 'under_review',
                                       'verified', 'revision_required', 'archived')),
  source             text        NOT NULL CHECK (source IN ('staff_upload', 'client_portal', 'intake_capture',
                                                            'ai_generated', 'template', 'system_export')),
  is_ai_generated    boolean     NOT NULL DEFAULT false,
  current_version_id uuid,
  verified_by        uuid,
  verified_at        timestamptz,
  acl_version        integer     NOT NULL DEFAULT 1,       -- bumped on visibility / access change → search reindex (FR-049)
  attrs              jsonb       NOT NULL DEFAULT '{}',
  search_tsv         tsvector GENERATED ALWAYS AS (to_tsvector('simple', coalesce(title, ''))) STORED,
  legal_hold         boolean     NOT NULL DEFAULT false,
  retention_until    date,
  created_at         timestamptz NOT NULL DEFAULT now(),
  created_by         uuid,
  updated_at         timestamptz NOT NULL DEFAULT now(),
  updated_by         uuid,
  row_version        integer     NOT NULL DEFAULT 1,
  archived_at        timestamptz,
  archived_by        uuid,
  archive_reason     text,
  -- AI drafts are fixed to Internal (DESIGN_GUIDE §5.1). An approved text reaches the
  -- client as a new lawyer-owned document or through a client update, never by flipping this row.
  CONSTRAINT ck_doc_ai_internal CHECK (NOT is_ai_generated OR visibility = 'internal'),
  CONSTRAINT ck_doc_quarantine_not_shared CHECK (status <> 'quarantined' OR visibility <> 'client_visible'),
  CHECK (status <> 'verified' OR verified_at IS NOT NULL),
  CHECK (status <> 'archived' OR archived_at IS NOT NULL)
);
CREATE INDEX ix_doc_context    ON doc_document (context_type, context_id) WHERE archived_at IS NULL;
CREATE INDEX ix_doc_matter     ON doc_document (matter_id, status) WHERE matter_id IS NOT NULL;
CREATE INDEX ix_doc_client     ON doc_document (client_id) WHERE client_id IS NOT NULL;
CREATE INDEX ix_doc_awaiting   ON doc_document (created_at) WHERE status IN ('received', 'under_review');
CREATE INDEX ix_doc_client_vis ON doc_document (matter_id) WHERE visibility = 'client_visible' AND archived_at IS NULL;
CREATE INDEX ix_doc_search     ON doc_document USING gin (search_tsv);
SELECT sys_attach_std_triggers('doc_document');

-- Versions never overwrite each other (FAQ Q52). One row per binary.
CREATE TABLE doc_version (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),
  document_id       uuid        NOT NULL REFERENCES doc_document (id),
  version_no        integer     NOT NULL,
  storage_ref       text        NOT NULL,                  -- bucket/key; never a public URL (INT-005)
  storage_region    text        NOT NULL,
  key_ref           text        NOT NULL,                  -- firm KMS key version used
  original_filename text        NOT NULL,                  -- DATA-007
  mime_type         text        NOT NULL,
  size_bytes        bigint      NOT NULL CHECK (size_bytes > 0),
  checksum_sha256   text        NOT NULL,                  -- FR-111; duplicate detection (ERR-007)
  uploaded_by       uuid,
  uploader_type     text        NOT NULL CHECK (uploader_type IN ('staff', 'client', 'system', 'ai')),
  received_at       timestamptz NOT NULL DEFAULT now(),
  scan_status       text        NOT NULL DEFAULT 'pending' CHECK (scan_status IN ('pending', 'clean', 'infected', 'error')),
  scanned_at        timestamptz,
  text_status       text        NOT NULL DEFAULT 'pending'
                    CHECK (text_status IN ('pending', 'extracted', 'ocr_done', 'not_applicable', 'failed')),
  text_ref          text,                                  -- extracted text object (for search / AI), not in the row
  page_count        integer,
  change_note       text,
  superseded_at     timestamptz,
  UNIQUE (document_id, version_no)
);
CREATE INDEX ix_doc_version_checksum ON doc_version (checksum_sha256);
CREATE UNIQUE INDEX ux_doc_version_storage ON doc_version (storage_ref);   -- one object, one version
CREATE INDEX ix_doc_version_scan     ON doc_version (received_at) WHERE scan_status = 'pending';

ALTER TABLE doc_document
  ADD CONSTRAINT fk_doc_current_version FOREIGN KEY (current_version_id) REFERENCES doc_version (id);

-- Evidence metadata (SRS "Evidence").
CREATE TABLE doc_evidence (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  document_id    uuid        NOT NULL REFERENCES doc_document (id),
  matter_id      uuid        NOT NULL,                     -- → mat_matter (soft)
  evidence_type  text        NOT NULL,                     -- cfg_code 'evidence_type'
  relevance      text        NOT NULL DEFAULT 'medium' CHECK (relevance IN ('high', 'medium', 'low')),
  why_it_matters text,
  status         text        NOT NULL DEFAULT 'proposed' CHECK (status IN ('proposed', 'accepted', 'excluded')),
  created_at     timestamptz NOT NULL DEFAULT now(),
  created_by     uuid,
  updated_at     timestamptz NOT NULL DEFAULT now(),
  updated_by     uuid,
  row_version    integer     NOT NULL DEFAULT 1,
  UNIQUE (document_id, matter_id)
);
CREATE INDEX ix_doc_evidence_matter ON doc_evidence (matter_id);
CREATE TRIGGER trg_touch BEFORE UPDATE ON doc_evidence FOR EACH ROW EXECUTE FUNCTION sys_touch();

-- Expected documents per matter: Missing / Requested / Received / Review /
-- Verified / Revision (FAQ Q60). Created from intake carry-over, checklists,
-- AI missing-item detection or by staff.
CREATE TABLE doc_requirement (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id        uuid        NOT NULL,                   -- → mat_matter (soft)
  name             text        NOT NULL,
  document_type    text,
  origin           text        NOT NULL CHECK (origin IN ('intake', 'checklist', 'ai_detected', 'staff')),
  status           text        NOT NULL DEFAULT 'missing'
                   CHECK (status IN ('missing', 'requested', 'received', 'under_review', 'verified',
                                     'revision_required', 'waived')),
  document_id      uuid        REFERENCES doc_document (id),
  client_action_id uuid,                                   -- → ptl_client_action (soft) when requested from the client
  due_at           timestamptz,
  waived_reason    text,
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  CHECK (status <> 'waived' OR waived_reason IS NOT NULL)
);
CREATE INDEX ix_doc_requirement_matter ON doc_requirement (matter_id, status);
CREATE INDEX ix_doc_requirement_open   ON doc_requirement (due_at) WHERE status IN ('missing', 'requested', 'revision_required');
SELECT sys_attach_std_triggers('doc_requirement');

-- Verification decisions and revision requests.
CREATE TABLE doc_review (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  document_id uuid        NOT NULL REFERENCES doc_document (id),
  version_id  uuid        NOT NULL REFERENCES doc_version (id),
  decision    text        NOT NULL CHECK (decision IN ('verified', 'revision_required', 'rejected')),
  comment     text,
  reviewed_by uuid        NOT NULL,
  reviewed_at timestamptz NOT NULL DEFAULT now(),
  CHECK (decision = 'verified' OR comment IS NOT NULL)
);
CREATE INDEX ix_doc_review_doc ON doc_review (document_id, reviewed_at);
SELECT sys_make_append_only('doc_review');

-- Visibility changes always go through the Change visibility dialog: reason,
-- suitability check for client_visible, access list for restricted.
CREATE TABLE doc_visibility_change (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),
  document_id       uuid        NOT NULL REFERENCES doc_document (id),
  from_visibility   text        NOT NULL,
  to_visibility     text        NOT NULL CHECK (to_visibility IN ('internal', 'client_visible', 'restricted')),
  reason            text        NOT NULL,
  suitability_check jsonb,                                 -- answers ticked for client_visible
  changed_by        uuid        NOT NULL,
  changed_at        timestamptz NOT NULL DEFAULT now(),
  CHECK (to_visibility <> 'client_visible' OR suitability_check IS NOT NULL)
);
CREATE INDEX ix_doc_visibility_change ON doc_visibility_change (document_id, changed_at);
SELECT sys_make_append_only('doc_visibility_change');

-- Views, downloads, shares and exports (FR-110, SEC-013). Monthly partitions.
CREATE TABLE doc_access_log (
  id          uuid        NOT NULL DEFAULT uuidv7(),
  occurred_at timestamptz NOT NULL DEFAULT now(),
  document_id uuid        NOT NULL,
  version_id  uuid,
  user_id     uuid,
  user_type   text        NOT NULL CHECK (user_type IN ('staff', 'client', 'external', 'auditor', 'system')),
  action      text        NOT NULL CHECK (action IN ('view', 'download', 'share', 'export', 'preview')),
  channel     text        NOT NULL CHECK (channel IN ('workspace', 'client_portal', 'api', 'ai_retrieval')),
  ip          inet,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);
CREATE TABLE doc_access_log_default PARTITION OF doc_access_log DEFAULT;
CREATE INDEX ix_doc_access_doc  ON doc_access_log (document_id, occurred_at DESC);
CREATE INDEX ix_doc_access_user ON doc_access_log (user_id, occurred_at DESC);
SELECT sys_make_append_only('doc_access_log');
