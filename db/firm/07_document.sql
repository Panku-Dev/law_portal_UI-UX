-- =============================================================================
-- FIRM DATABASE · 07 · Documents, versions and evidence (shared capability)
-- The database holds metadata and access context only; binaries live in the
-- firm's private object storage bucket, encrypted with the firm's key (FR-107).
-- Visibility uses exactly three values: internal, client_visible, restricted.
-- Requirements: FR-018, FR-065, FR-071, FR-107..111, FR-122, DATA-006, DATA-007,
-- ERR-003, ERR-007, FAQ Q51..Q60.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE doc_document (
  id                 BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  title              VARCHAR(300)  NOT NULL,                 -- display name; original filename is on the version
  document_type      VARCHAR(64),                                 -- cfg_code 'document_type'
  context_type       VARCHAR(64)   NOT NULL,                 -- 'matter', 'intake', 'client', 'obligation', 'client_action', 'template'
  context_id         BINARY(16)    NOT NULL,
  matter_id          BINARY(16),                                 -- → mat_matter (soft), denormalised for ACL and search
  client_id          BINARY(16),                                 -- → crm_client (soft)
  visibility         VARCHAR(64)   NOT NULL DEFAULT 'internal'
                     CHECK (visibility IN ('internal', 'client_visible', 'restricted')),
  status             VARCHAR(64)   NOT NULL DEFAULT 'received'
                     CHECK (status IN ('requested', 'received', 'scanning', 'quarantined', 'under_review',
                                       'verified', 'revision_required', 'archived')),
  source             VARCHAR(64)   NOT NULL CHECK (source IN ('staff_upload', 'client_portal', 'intake_capture',
                                                            'ai_generated', 'template', 'system_export')),
  is_ai_generated    BOOLEAN       NOT NULL DEFAULT false,
  current_version_id BINARY(16),
  verified_by        BINARY(16),
  verified_at        DATETIME(6),
  acl_version        INTEGER       NOT NULL DEFAULT 1,       -- bumped on visibility / access change → search reindex (FR-049)
  attrs              JSON          NOT NULL DEFAULT (JSON_OBJECT()),
  retention_until    DATE,
  created_at         DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by         BINARY(16),
  updated_at         DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by         BINARY(16),
  row_version        INTEGER       NOT NULL DEFAULT 1,
  archived_at        DATETIME(6),
  archived_by        BINARY(16),
  archive_reason     VARCHAR(1000),
  -- AI drafts are fixed to Internal (DESIGN_GUIDE §5.1). An approved text reaches the
  -- client as a new lawyer-owned document or through a client update, never by flipping this row.
  CONSTRAINT ck_doc_ai_internal CHECK (NOT is_ai_generated OR visibility = 'internal'),
  CONSTRAINT ck_doc_ai_flag CHECK (source <> 'ai_generated' OR is_ai_generated),   -- the flag cannot be skipped
  CONSTRAINT ck_doc_quarantine_not_shared CHECK (status <> 'quarantined' OR visibility <> 'client_visible'),
  CHECK (status <> 'verified' OR verified_at IS NOT NULL),
  CHECK (status <> 'archived' OR archived_at IS NOT NULL)
);
CREATE INDEX ix_doc_context    ON doc_document (context_type, context_id);
CREATE INDEX ix_doc_matter     ON doc_document (matter_id, status);
CREATE INDEX ix_doc_client     ON doc_document (client_id);
CREATE INDEX ix_doc_awaiting   ON doc_document (status, created_at);          -- review queues
CREATE FULLTEXT INDEX ft_doc_document ON doc_document (title);   -- document text itself lives in the search service
CREATE TRIGGER doc_document_no_delete BEFORE DELETE ON doc_document FOR EACH ROW CALL sys_forbid_delete('doc_document');

-- Versions never overwrite each other (FAQ Q52). One row per binary.
CREATE TABLE doc_version (
  id                BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  document_id       BINARY(16)   NOT NULL,
  version_no        INTEGER      NOT NULL,
  storage_ref       VARCHAR(255) NOT NULL,                  -- bucket/key; never a public URL (INT-005)
  storage_region    VARCHAR(255) NOT NULL,
  key_ref           VARCHAR(255) NOT NULL,                  -- firm KMS key version used
  original_filename VARCHAR(255) NOT NULL,                  -- DATA-007
  mime_type         VARCHAR(255) NOT NULL,
  size_bytes        BIGINT       NOT NULL CHECK (size_bytes > 0),
  checksum_sha256   VARCHAR(255) NOT NULL,                  -- FR-111; duplicate detection (ERR-007)
  uploaded_by       BINARY(16),
  uploader_type     VARCHAR(64)  NOT NULL CHECK (uploader_type IN ('staff', 'client', 'system', 'ai')),
  received_at       DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  scan_status       VARCHAR(64)  NOT NULL DEFAULT 'pending' CHECK (scan_status IN ('pending', 'clean', 'infected', 'error')),
  scanned_at        DATETIME(6),
  text_status       VARCHAR(64)  NOT NULL DEFAULT 'pending'
                    CHECK (text_status IN ('pending', 'extracted', 'ocr_done', 'not_applicable', 'failed')),
  text_ref          VARCHAR(255),                                  -- extracted text object (for search / AI), not in the row
  page_count        INTEGER,
  change_note       TEXT,
  superseded_at     DATETIME(6),
  UNIQUE (document_id, version_no),
  FOREIGN KEY (document_id) REFERENCES doc_document (id)
);
CREATE INDEX ix_doc_version_checksum ON doc_version (checksum_sha256);
CREATE UNIQUE INDEX ux_doc_version_storage ON doc_version (storage_ref);  -- one object, one version
CREATE INDEX ix_doc_version_scan     ON doc_version (scan_status, received_at);   -- scanner queue
CREATE UNIQUE INDEX ux_doc_version_doc ON doc_version (document_id, id);       -- target of the current-version FK
CREATE TRIGGER doc_version_no_delete BEFORE DELETE ON doc_version FOR EACH ROW CALL sys_forbid_delete('doc_version');

-- The stored file of a version never changes (DATA-007, FAQ Q52): a new file is
-- a new version. Only scan, text extraction and superseded state move on.
DELIMITER $$
CREATE TRIGGER doc_version_keep_file BEFORE UPDATE ON doc_version FOR EACH ROW
BEGIN
  IF NOT (NEW.document_id <=> OLD.document_id AND NEW.version_no <=> OLD.version_no
          AND NEW.storage_ref <=> OLD.storage_ref AND NEW.storage_region <=> OLD.storage_region
          AND NEW.key_ref <=> OLD.key_ref AND NEW.original_filename <=> OLD.original_filename
          AND NEW.mime_type <=> OLD.mime_type AND NEW.size_bytes <=> OLD.size_bytes
          AND NEW.checksum_sha256 <=> OLD.checksum_sha256 AND NEW.uploaded_by <=> OLD.uploaded_by
          AND NEW.uploader_type <=> OLD.uploader_type AND NEW.received_at <=> OLD.received_at) THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'A stored file version never changes; upload a new version';
  END IF;
END$$
DELIMITER ;

-- The current version must be a version of this document.
ALTER TABLE doc_document
  ADD CONSTRAINT fk_doc_current_version FOREIGN KEY (id, current_version_id) REFERENCES doc_version (document_id, id);

-- Evidence metadata (SRS "Evidence").
CREATE TABLE doc_evidence (
  id             BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  document_id    BINARY(16)   NOT NULL,
  matter_id      BINARY(16)   NOT NULL,                     -- → mat_matter (soft)
  evidence_type  VARCHAR(64)  NOT NULL,                     -- cfg_code 'evidence_type'
  relevance      VARCHAR(255) NOT NULL DEFAULT 'medium' CHECK (relevance IN ('high', 'medium', 'low')),
  why_it_matters TEXT,
  status         VARCHAR(64)  NOT NULL DEFAULT 'proposed' CHECK (status IN ('proposed', 'accepted', 'excluded')),
  created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by     BINARY(16),
  updated_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by     BINARY(16),
  row_version    INTEGER      NOT NULL DEFAULT 1,
  UNIQUE (document_id, matter_id),
  FOREIGN KEY (document_id) REFERENCES doc_document (id)
);
CREATE INDEX ix_doc_evidence_matter ON doc_evidence (matter_id);

-- Expected documents per matter: Missing / Requested / Received / Review /
-- Verified / Revision (FAQ Q60). Created from intake carry-over, checklists,
-- AI missing-item detection or by staff.
CREATE TABLE doc_requirement (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id        BINARY(16)    NOT NULL,                   -- → mat_matter (soft)
  name             VARCHAR(300)  NOT NULL,
  document_type    VARCHAR(64),
  origin           VARCHAR(64)   NOT NULL CHECK (origin IN ('intake', 'checklist', 'ai_detected', 'staff')),
  status           VARCHAR(64)   NOT NULL DEFAULT 'missing'
                   CHECK (status IN ('missing', 'requested', 'received', 'under_review', 'verified',
                                     'revision_required', 'waived')),
  document_id      BINARY(16),
  client_action_id BINARY(16),                                   -- → ptl_client_action (soft) when requested from the client
  due_at           DATETIME(6),
  waived_reason    VARCHAR(1000),
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  CHECK (status <> 'waived' OR waived_reason IS NOT NULL),
  FOREIGN KEY (document_id) REFERENCES doc_document (id)
);
CREATE INDEX ix_doc_requirement_matter ON doc_requirement (matter_id, status);
CREATE INDEX ix_doc_requirement_open   ON doc_requirement (due_at);
CREATE TRIGGER doc_requirement_no_delete BEFORE DELETE ON doc_requirement FOR EACH ROW CALL sys_forbid_delete('doc_requirement');

-- Verification decisions and revision requests.
CREATE TABLE doc_review (
  id          BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  document_id BINARY(16)  NOT NULL,
  version_id  BINARY(16)  NOT NULL,
  decision    VARCHAR(64) NOT NULL CHECK (decision IN ('verified', 'revision_required', 'rejected')),
  comment     TEXT,
  reviewed_by BINARY(16)  NOT NULL,
  reviewed_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CHECK (decision = 'verified' OR comment IS NOT NULL),
  FOREIGN KEY (document_id) REFERENCES doc_document (id),
  FOREIGN KEY (version_id) REFERENCES doc_version (id)
);
CREATE INDEX ix_doc_review_doc ON doc_review (document_id, reviewed_at);
CREATE TRIGGER doc_review_no_update BEFORE UPDATE ON doc_review FOR EACH ROW CALL sys_append_only('doc_review');
CREATE TRIGGER doc_review_no_delete BEFORE DELETE ON doc_review FOR EACH ROW CALL sys_append_only('doc_review');

-- Visibility changes always go through the Change visibility dialog: reason,
-- suitability check for client_visible, access list for restricted.
CREATE TABLE doc_visibility_change (
  id                BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  document_id       BINARY(16)    NOT NULL,
  from_visibility   VARCHAR(255)  NOT NULL,
  to_visibility     VARCHAR(255)  NOT NULL CHECK (to_visibility IN ('internal', 'client_visible', 'restricted')),
  reason            VARCHAR(1000) NOT NULL,
  suitability_check JSON,                                 -- answers ticked for client_visible
  changed_by        BINARY(16)    NOT NULL,
  changed_at        DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CHECK (to_visibility <> 'client_visible' OR suitability_check IS NOT NULL),
  FOREIGN KEY (document_id) REFERENCES doc_document (id)
);
CREATE INDEX ix_doc_visibility_change ON doc_visibility_change (document_id, changed_at);
CREATE TRIGGER doc_visibility_change_no_update BEFORE UPDATE ON doc_visibility_change FOR EACH ROW CALL sys_append_only('doc_visibility_change');
CREATE TRIGGER doc_visibility_change_no_delete BEFORE DELETE ON doc_visibility_change FOR EACH ROW CALL sys_append_only('doc_visibility_change');

-- Views, downloads, shares and exports (FR-110, SEC-013). Monthly partitions.
CREATE TABLE doc_access_log (
  id          BINARY(16)   NOT NULL DEFAULT (UUID_TO_BIN(UUID(), 1)),
  occurred_at DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  document_id BINARY(16)   NOT NULL,
  version_id  BINARY(16),
  matter_id   BINARY(16),                                -- → mat_matter (soft): a matter legal hold covers its access log
  user_id     BINARY(16),
  user_type   VARCHAR(64)  NOT NULL CHECK (user_type IN ('staff', 'client', 'external', 'auditor', 'system')),
  action      VARCHAR(100) NOT NULL CHECK (action IN ('view', 'download', 'share', 'export', 'preview')),
  channel     VARCHAR(64)  NOT NULL CHECK (channel IN ('workspace', 'client_portal', 'api', 'ai_retrieval')),
  ip          VARCHAR(45),
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE COLUMNS (occurred_at) (PARTITION pmax VALUES LESS THAN (MAXVALUE));
CREATE INDEX ix_doc_access_doc  ON doc_access_log (document_id, occurred_at DESC);
CREATE INDEX ix_doc_access_user ON doc_access_log (user_id, occurred_at DESC);
CREATE INDEX ix_doc_access_matter ON doc_access_log (matter_id, occurred_at DESC);
CREATE TRIGGER doc_access_log_no_update BEFORE UPDATE ON doc_access_log FOR EACH ROW CALL sys_append_only('doc_access_log');
CREATE TRIGGER doc_access_log_no_delete BEFORE DELETE ON doc_access_log FOR EACH ROW CALL sys_append_only('doc_access_log');
