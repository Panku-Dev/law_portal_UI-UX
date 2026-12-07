-- =============================================================================
-- FIRM DATABASE · 10 · Client portal, client actions, client updates, messages (M6)
-- The portal is a restricted view/action layer over the same records, not a
-- separate database (FAQ Q91). Portal reads go through the ptl_v_* views in
-- 15_access.sql. Channels are portal and email only (no WhatsApp sending).
-- Requirements: FR-020, FR-034, FR-038, FR-061..072, SEC-AUTH-004, SRS §6.2.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- Which client organisations a portal user belongs to, and as what.
CREATE TABLE ptl_membership (
  id              BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id         BINARY(16)    NOT NULL,                     -- → iam_user (soft), user_type = 'client'
  client_id       BINARY(16)    NOT NULL,                     -- → crm_client (soft)
  contact_id      BINARY(16),                                     -- → crm_contact (soft)
  portal_role     VARCHAR(255)  NOT NULL DEFAULT 'client_user' CHECK (portal_role IN ('client_admin', 'client_user')),
  matter_scope    VARCHAR(255)  NOT NULL DEFAULT 'selected' CHECK (matter_scope IN ('all', 'selected')),
  status          VARCHAR(64)   NOT NULL DEFAULT 'pending_firm_approval'
                 CHECK (status IN ('pending_firm_approval', 'active', 'suspended', 'removed')),
  invited_by      BINARY(16),
  invited_by_type VARCHAR(64)   NOT NULL DEFAULT 'staff' CHECK (invited_by_type IN ('staff', 'client_admin')),
  approved_by     BINARY(16),                                     -- firm approves new client users
  approved_at     DATETIME(6),
  removed_reason  VARCHAR(1000),
  created_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by      BINARY(16),
  row_version     INTEGER       NOT NULL DEFAULT 1,
  live_key        TINYINT       AS (IF(status <> 'removed', 1, NULL)) VIRTUAL,
  CHECK (status <> 'active' OR approved_at IS NOT NULL)
);
CREATE UNIQUE INDEX ux_ptl_membership ON ptl_membership (user_id, client_id, live_key);   -- one live membership per organisation
CREATE INDEX ix_ptl_membership_client ON ptl_membership (client_id);
CREATE TRIGGER ptl_membership_no_delete BEFORE DELETE ON ptl_membership FOR EACH ROW CALL sys_forbid_delete('ptl_membership');

CREATE TABLE ptl_matter_access (
  membership_id BINARY(16)  NOT NULL,
  matter_id     BINARY(16)  NOT NULL,                      -- → mat_matter (soft)
  granted_by    BINARY(16)  NOT NULL,
  granted_at    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  revoked_at    DATETIME(6),
  revoked_by    BINARY(16),
  PRIMARY KEY (membership_id, matter_id),
  FOREIGN KEY (membership_id) REFERENCES ptl_membership (id)
);
CREATE INDEX ix_ptl_matter_access_matter ON ptl_matter_access (matter_id);

-- Client actions (SRS "Client Action", §6.2): upload, acknowledge, approve,
-- answer. "Overdue" is derived from due_at (rpt_v_client_action_state).
CREATE TABLE ptl_client_action (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  action_no        VARCHAR(64)   NOT NULL UNIQUE,            -- CA-2026-0045
  client_id        BINARY(16)    NOT NULL,
  matter_id        BINARY(16),
  context_type     VARCHAR(64),                                   -- 'doc_requirement', 'obligation', 'client_update'
  context_id       BINARY(16),
  action_type      VARCHAR(64)   NOT NULL CHECK (action_type IN ('upload', 'acknowledge', 'approve', 'answer')),
  request_type     VARCHAR(64),                                   -- cfg_code 'client_request_type'
  title            VARCHAR(300)  NOT NULL,
  message          TEXT,
  questions        JSON,                                  -- for 'answer'
  subject_ref      JSON,                                  -- document + version to read / approve
  due_at           DATETIME(6),
  status           VARCHAR(64)   NOT NULL DEFAULT 'draft'
                   CHECK (status IN ('draft', 'sent', 'viewed', 'responded', 'under_review', 'completed', 'cancelled')),
  requested_by     BINARY(16)    NOT NULL,
  approved_by      BINARY(16),                                   -- needed when the request carries legal content
  sent_at          DATETIME(6),
  viewed_at        DATETIME(6),
  responded_at     DATETIME(6),
  completed_at     DATETIME(6),
  cancelled_reason VARCHAR(1000),
  cancelled_at     DATETIME(6),
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  CHECK (status = 'draft' OR status = 'cancelled' OR sent_at IS NOT NULL),
  CHECK (status <> 'cancelled' OR cancelled_reason IS NOT NULL)
);
CREATE INDEX ix_ptl_action_client ON ptl_client_action (client_id, status, due_at);
CREATE INDEX ix_ptl_action_matter ON ptl_client_action (matter_id, status);
CREATE INDEX ix_ptl_action_open   ON ptl_client_action (due_at);
CREATE TRIGGER ptl_client_action_no_delete BEFORE DELETE ON ptl_client_action FOR EACH ROW CALL sys_forbid_delete('ptl_client_action');

CREATE TABLE ptl_action_recipient (
  action_id   BINARY(16)  NOT NULL,
  user_id     BINARY(16)  NOT NULL,                               -- portal user
  notified_at DATETIME(6),
  PRIMARY KEY (action_id, user_id),
  FOREIGN KEY (action_id) REFERENCES ptl_client_action (id)
);

-- Client responses: answers, uploads, read confirmations, approve / ask for changes.
CREATE TABLE ptl_action_response (
  id            BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  action_id     BINARY(16)  NOT NULL,
  responder_id  BINARY(16)  NOT NULL,
  response_type VARCHAR(64) NOT NULL CHECK (response_type IN ('answer', 'upload', 'acknowledged', 'approved',
                                                                'changes_requested')),
  body          JSON,                                   -- answers or comment
  document_id   BINARY(16),                                    -- → doc_document (soft) for uploads
  version_seen  JSON,                                   -- version the client approved / read (recorded)
  responded_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CHECK (response_type <> 'changes_requested' OR body IS NOT NULL),
  FOREIGN KEY (action_id) REFERENCES ptl_client_action (id)
);
CREATE INDEX ix_ptl_response_action ON ptl_action_response (action_id, responded_at);
CREATE TRIGGER ptl_action_response_no_update BEFORE UPDATE ON ptl_action_response FOR EACH ROW CALL sys_append_only('ptl_action_response');
CREATE TRIGGER ptl_action_response_no_delete BEFORE DELETE ON ptl_action_response FOR EACH ROW CALL sys_append_only('ptl_action_response');

-- Client updates: AI draft (optional) → lawyer text → approval → delivery.
CREATE TABLE ptl_client_update (
  id            BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id     BINARY(16)   NOT NULL,
  client_id     BINARY(16)   NOT NULL,
  subject       VARCHAR(300) NOT NULL,
  ai_draft      VARCHAR(255),                                    -- as generated; kept separately (FR-036)
  ai_source_ref JSON,                                   -- assessment version / ai_job
  body          TEXT         NOT NULL,                    -- lawyer-edited text
  approved_body TEXT,                                    -- frozen text the client sees
  status        VARCHAR(64)  NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'awaiting_approval', 'changes_requested', 'approved_sent', 'withdrawn')),
  channels      JSON                 NOT NULL DEFAULT (JSON_ARRAY('portal')), -- portal, email
  change_note   TEXT,
  prepared_by   BINARY(16)   NOT NULL,
  approved_by   BINARY(16),
  approved_at   DATETIME(6),
  sent_at       DATETIME(6),
  created_at    DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at    DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by    BINARY(16),
  row_version   INTEGER      NOT NULL DEFAULT 1,
  CHECK (JSON_CONTAINS(JSON_ARRAY('portal', 'email'), channels)),
  CHECK (status <> 'approved_sent' OR (approved_by IS NOT NULL AND approved_body IS NOT NULL AND sent_at IS NOT NULL)),
  CHECK (status <> 'changes_requested' OR change_note IS NOT NULL)
);
CREATE INDEX ix_ptl_update_matter ON ptl_client_update (matter_id, created_at DESC);
CREATE INDEX ix_ptl_update_pending ON ptl_client_update (created_at);
CREATE TRIGGER ptl_client_update_no_delete BEFORE DELETE ON ptl_client_update FOR EACH ROW CALL sys_forbid_delete('ptl_client_update');

CREATE TABLE ptl_update_delivery (
  update_id    BINARY(16)  NOT NULL,
  user_id      BINARY(16)  NOT NULL,
  channel      VARCHAR(64) NOT NULL CHECK (channel IN ('portal', 'email')),
  status       VARCHAR(64) NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'delivered', 'failed', 'read')),
  delivered_at DATETIME(6),
  read_at      DATETIME(6),
  PRIMARY KEY (update_id, user_id, channel),
  FOREIGN KEY (update_id) REFERENCES ptl_client_update (id)
);

-- Secure portal messages, logged in the matter communication record (FR-067, FR-020).
CREATE TABLE msg_thread (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  client_id       BINARY(16)   NOT NULL,
  matter_id       BINARY(16),
  kind            VARCHAR(64)  NOT NULL DEFAULT 'conversation' CHECK (kind IN ('conversation', 'call_request', 'help')),
  subject         VARCHAR(300) NOT NULL,
  status          VARCHAR(64)  NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed')),
  last_message_at DATETIME(6),
  created_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by      BINARY(16)
);
CREATE INDEX ix_msg_thread_client ON msg_thread (client_id, last_message_at DESC);
CREATE INDEX ix_msg_thread_matter ON msg_thread (matter_id);

CREATE TABLE msg_participant (
  thread_id BINARY(16)  NOT NULL,
  user_id   BINARY(16)  NOT NULL,
  side      VARCHAR(64) NOT NULL CHECK (side IN ('firm', 'client')),
  joined_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  left_at   DATETIME(6),
  PRIMARY KEY (thread_id, user_id),
  FOREIGN KEY (thread_id) REFERENCES msg_thread (id)
);

-- Candidate for monthly partitioning when volume grows (see design §6.4).
CREATE TABLE msg_message (
  id           BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  thread_id    BINARY(16)   NOT NULL,
  sender_id    BINARY(16)   NOT NULL,
  sender_side  VARCHAR(255) NOT NULL CHECK (sender_side IN ('firm', 'client')),
  body         TEXT         NOT NULL,
  attachments  JSON                 NOT NULL DEFAULT (JSON_ARRAY()),          -- → doc_document (soft)
  sent_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  edited_at    DATETIME(6),
  withdrawn_at DATETIME(6),
  FOREIGN KEY (thread_id) REFERENCES msg_thread (id)
);
CREATE INDEX ix_msg_message_thread ON msg_message (thread_id, sent_at);

CREATE TABLE msg_receipt (
  message_id BINARY(16)  NOT NULL,
  user_id    BINARY(16)  NOT NULL,
  read_at    DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (message_id, user_id),
  FOREIGN KEY (message_id) REFERENCES msg_message (id)
);
