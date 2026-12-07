-- =============================================================================
-- FIRM SCHEMA · 10 · Client portal, client actions, client updates, messages (M6)
-- The portal is a restricted view/action layer over the same records, not a
-- separate database (FAQ Q91). Portal reads go through the ptl_v_* views in
-- 15_access.sql. Channels are portal and email only (no WhatsApp sending).
-- Requirements: FR-020, FR-034, FR-038, FR-061..072, SEC-AUTH-004, SRS §6.2.
-- =============================================================================

-- Which client organisations a portal user belongs to, and as what.
CREATE TABLE ptl_membership (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_id        uuid        NOT NULL,                     -- → iam_user (soft), user_type = 'client'
  client_id      uuid        NOT NULL,                     -- → crm_client (soft)
  contact_id     uuid,                                     -- → crm_contact (soft)
  portal_role    text        NOT NULL DEFAULT 'client_user' CHECK (portal_role IN ('client_admin', 'client_user')),
  matter_scope   text        NOT NULL DEFAULT 'selected' CHECK (matter_scope IN ('all', 'selected')),
  status         text        NOT NULL DEFAULT 'pending_firm_approval'
                 CHECK (status IN ('pending_firm_approval', 'active', 'suspended', 'removed')),
  invited_by     uuid,
  invited_by_type text       NOT NULL DEFAULT 'staff' CHECK (invited_by_type IN ('staff', 'client_admin')),
  approved_by    uuid,                                     -- firm approves new client users
  approved_at    timestamptz,
  removed_reason text,
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now(),
  updated_by     uuid,
  row_version    integer     NOT NULL DEFAULT 1,
  CHECK (status <> 'active' OR approved_at IS NOT NULL)
);
CREATE UNIQUE INDEX ux_ptl_membership ON ptl_membership (user_id, client_id) WHERE status <> 'removed';
CREATE INDEX ix_ptl_membership_client ON ptl_membership (client_id) WHERE status = 'active';
SELECT sys_attach_std_triggers('ptl_membership');

CREATE TABLE ptl_matter_access (
  membership_id uuid        NOT NULL REFERENCES ptl_membership (id),
  matter_id     uuid        NOT NULL,                      -- → mat_matter (soft)
  granted_by    uuid        NOT NULL,
  granted_at    timestamptz NOT NULL DEFAULT now(),
  revoked_at    timestamptz,
  revoked_by    uuid,
  PRIMARY KEY (membership_id, matter_id)
);
CREATE INDEX ix_ptl_matter_access_matter ON ptl_matter_access (matter_id) WHERE revoked_at IS NULL;

-- Client actions (SRS "Client Action", §6.2): upload, acknowledge, approve,
-- answer. "Overdue" is derived from due_at (rpt_v_client_action_state).
CREATE TABLE ptl_client_action (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  action_no        text        NOT NULL UNIQUE,            -- CA-2026-0045
  client_id        uuid        NOT NULL,
  matter_id        uuid,
  context_type     text,                                   -- 'doc_requirement', 'obligation', 'client_update'
  context_id       uuid,
  action_type      text        NOT NULL CHECK (action_type IN ('upload', 'acknowledge', 'approve', 'answer')),
  request_type     text,                                   -- cfg_code 'client_request_type'
  title            text        NOT NULL,
  message          text,
  questions        jsonb,                                  -- for 'answer'
  subject_ref      jsonb,                                  -- document + version to read / approve
  due_at           timestamptz,
  status           text        NOT NULL DEFAULT 'draft'
                   CHECK (status IN ('draft', 'sent', 'viewed', 'responded', 'under_review', 'completed', 'cancelled')),
  requested_by     uuid        NOT NULL,
  approved_by      uuid,                                   -- needed when the request carries legal content
  sent_at          timestamptz,
  viewed_at        timestamptz,
  responded_at     timestamptz,
  completed_at     timestamptz,
  cancelled_reason text,
  cancelled_at     timestamptz,
  created_at       timestamptz NOT NULL DEFAULT now(),
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  CHECK (status = 'draft' OR status = 'cancelled' OR sent_at IS NOT NULL),
  CHECK (status <> 'cancelled' OR cancelled_reason IS NOT NULL)
);
CREATE INDEX ix_ptl_action_client ON ptl_client_action (client_id, status, due_at);
CREATE INDEX ix_ptl_action_matter ON ptl_client_action (matter_id, status);
CREATE INDEX ix_ptl_action_open   ON ptl_client_action (due_at) WHERE status IN ('sent', 'viewed');
SELECT sys_attach_std_triggers('ptl_client_action');

CREATE TABLE ptl_action_recipient (
  action_id   uuid NOT NULL REFERENCES ptl_client_action (id),
  user_id     uuid NOT NULL,                               -- portal user
  notified_at timestamptz,
  PRIMARY KEY (action_id, user_id)
);

-- Client responses: answers, uploads, read confirmations, approve / ask for changes.
CREATE TABLE ptl_action_response (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  action_id       uuid        NOT NULL REFERENCES ptl_client_action (id),
  responder_id    uuid        NOT NULL,
  response_type   text        NOT NULL CHECK (response_type IN ('answer', 'upload', 'acknowledged', 'approved',
                                                                'changes_requested')),
  body            jsonb,                                   -- answers or comment
  document_id     uuid,                                    -- → doc_document (soft) for uploads
  version_seen    jsonb,                                   -- version the client approved / read (recorded)
  responded_at    timestamptz NOT NULL DEFAULT now(),
  CHECK (response_type <> 'changes_requested' OR body IS NOT NULL)
);
CREATE INDEX ix_ptl_response_action ON ptl_action_response (action_id, responded_at);
SELECT sys_make_append_only('ptl_action_response');

-- Client updates: AI draft (optional) → lawyer text → approval → delivery.
CREATE TABLE ptl_client_update (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id       uuid        NOT NULL,
  client_id       uuid        NOT NULL,
  subject         text        NOT NULL,
  ai_draft        text,                                    -- as generated; kept separately (FR-036)
  ai_source_ref   jsonb,                                   -- assessment version / ai_job
  body            text        NOT NULL,                    -- lawyer-edited text
  approved_body   text,                                    -- frozen text the client sees
  status          text        NOT NULL DEFAULT 'draft'
                  CHECK (status IN ('draft', 'awaiting_approval', 'changes_requested', 'approved_sent', 'withdrawn')),
  channels        text[]      NOT NULL DEFAULT '{portal}', -- portal, email
  change_note     text,
  prepared_by     uuid        NOT NULL,
  approved_by     uuid,
  approved_at     timestamptz,
  sent_at         timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now(),
  updated_by      uuid,
  row_version     integer     NOT NULL DEFAULT 1,
  CHECK (channels <@ ARRAY['portal', 'email']),
  CHECK (status <> 'approved_sent' OR (approved_by IS NOT NULL AND approved_body IS NOT NULL AND sent_at IS NOT NULL)),
  CHECK (status <> 'changes_requested' OR change_note IS NOT NULL)
);
CREATE INDEX ix_ptl_update_matter ON ptl_client_update (matter_id, created_at DESC);
CREATE INDEX ix_ptl_update_pending ON ptl_client_update (created_at) WHERE status = 'awaiting_approval';
SELECT sys_attach_std_triggers('ptl_client_update');

CREATE TABLE ptl_update_delivery (
  update_id    uuid        NOT NULL REFERENCES ptl_client_update (id),
  user_id      uuid        NOT NULL,
  channel      text        NOT NULL CHECK (channel IN ('portal', 'email')),
  status       text        NOT NULL DEFAULT 'queued' CHECK (status IN ('queued', 'delivered', 'failed', 'read')),
  delivered_at timestamptz,
  read_at      timestamptz,
  PRIMARY KEY (update_id, user_id, channel)
);

-- Secure portal messages, logged in the matter communication record (FR-067, FR-020).
CREATE TABLE msg_thread (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  client_id   uuid        NOT NULL,
  matter_id   uuid,
  kind        text        NOT NULL DEFAULT 'conversation' CHECK (kind IN ('conversation', 'call_request', 'help')),
  subject     text        NOT NULL,
  status      text        NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed')),
  last_message_at timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now(),
  created_by  uuid
);
CREATE INDEX ix_msg_thread_client ON msg_thread (client_id, last_message_at DESC);
CREATE INDEX ix_msg_thread_matter ON msg_thread (matter_id) WHERE matter_id IS NOT NULL;

CREATE TABLE msg_participant (
  thread_id uuid NOT NULL REFERENCES msg_thread (id),
  user_id   uuid NOT NULL,
  side      text NOT NULL CHECK (side IN ('firm', 'client')),
  joined_at timestamptz NOT NULL DEFAULT now(),
  left_at   timestamptz,
  PRIMARY KEY (thread_id, user_id)
);

-- Candidate for monthly partitioning when volume grows (see design §6.4).
CREATE TABLE msg_message (
  id           uuid        PRIMARY KEY DEFAULT uuidv7(),
  thread_id    uuid        NOT NULL REFERENCES msg_thread (id),
  sender_id    uuid        NOT NULL,
  sender_side  text        NOT NULL CHECK (sender_side IN ('firm', 'client')),
  body         text        NOT NULL,
  attachments  uuid[]      NOT NULL DEFAULT '{}',          -- → doc_document (soft)
  sent_at      timestamptz NOT NULL DEFAULT now(),
  edited_at    timestamptz,
  withdrawn_at timestamptz
);
CREATE INDEX ix_msg_message_thread ON msg_message (thread_id, sent_at);

CREATE TABLE msg_receipt (
  message_id uuid        NOT NULL REFERENCES msg_message (id),
  user_id    uuid        NOT NULL,
  read_at    timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (message_id, user_id)
);
