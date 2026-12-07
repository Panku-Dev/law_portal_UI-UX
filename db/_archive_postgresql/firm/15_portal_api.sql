-- =============================================================================
-- FIRM SCHEMA · 15 · Client portal API (everything the portal role may call)
-- -----------------------------------------------------------------------------
-- The portal database role has NO table privileges. It may only:
--   * SELECT the ptl_v_* views (13_access.sql and below), and
--   * EXECUTE the ptl_* functions below (SECURITY DEFINER, owned by the firm
--     owner role, search_path pinned at creation, ending in pg_temp).
--
-- Per transaction the portal API sets (after authenticating the cookie):
--   SET LOCAL app.user_id    = '<portal user uuid>';
--   SET LOCAL app.client_id  = '<active organisation uuid>';
--   SET LOCAL app.session_id = '<iam_session uuid>';
--   SET LOCAL app.request_id = '<trace id>';            -- optional
-- Every function re-checks: live session + active membership + record
-- visibility, and answers "Not found, or no access" for anything the user may
-- not see, so ids and titles never leak (SEC-AUTH-010, ERR-002).
--
-- Each write also records an aud_event row and a sys_outbox event; the
-- notification service tells the lawyer (FR-066, SRS §6.2 "Responded").
-- Requirements: FR-061..072, FR-020, FR-034, FR-038, FR-110, DATA-006, ERR-003, ERR-007.
-- =============================================================================

-- SECURITY DEFINER functions below capture this search_path (SET search_path
-- FROM CURRENT). pg_temp goes last so a temporary table can never shadow a firm table.
SELECT set_config('search_path', current_schema() || ', public, pg_temp', false);

-- ---------------------------------------------------------------------------
-- Session helpers
-- ---------------------------------------------------------------------------

-- Signed-in portal user with a live session, or NULL (organisation not needed).
CREATE FUNCTION ptl_session_user() RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path FROM CURRENT AS $$
  SELECT u.id
  FROM iam_user u
  JOIN iam_session s ON s.user_id = u.id
  WHERE u.id = nullif(current_setting('app.user_id', true), '')::uuid
    AND s.id = nullif(current_setting('app.session_id', true), '')::uuid
    AND u.status = 'active' AND u.user_type = 'client'
    AND s.portal = 'client_portal' AND s.revoked_at IS NULL
    AND s.idle_expires_at > now() AND s.absolute_expires_at > now()
$$;

CREATE TYPE ptl_context AS (
  membership_id uuid,
  user_id       uuid,
  client_id     uuid,
  portal_role   text,
  user_name     text
);

-- Generic refusal. Same message for "does not exist" and "not yours".
CREATE FUNCTION ptl_deny() RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  RAISE EXCEPTION 'Not found, or no access' USING ERRCODE = 'insufficient_privilege';
END $$;

CREATE FUNCTION ptl_require_context() RETURNS ptl_context
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context;
BEGIN
  SELECT m.id, m.user_id, m.client_id, m.portal_role, u.full_name
    INTO v.membership_id, v.user_id, v.client_id, v.portal_role, v.user_name
  FROM ptl_membership m
  JOIN iam_user u ON u.id = m.user_id
  WHERE m.id = ptl_session_membership();
  IF v.membership_id IS NULL THEN
    RAISE EXCEPTION 'Not signed in, or no access' USING ERRCODE = 'insufficient_privilege';
  END IF;
  RETURN v;
END $$;

CREATE FUNCTION ptl_require_admin() RETURNS ptl_context
LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context := ptl_require_context();
BEGIN
  IF v.portal_role <> 'client_admin' THEN
    PERFORM ptl_deny();
  END IF;
  RETURN v;
END $$;

-- Audit row + outbox event for every portal write.
CREATE FUNCTION ptl_log(p_ctx ptl_context, p_event text, p_entity_type text, p_entity_id uuid,
                        p_matter_id uuid, p_summary text, p_data jsonb DEFAULT '{}')
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v_request text := nullif(current_setting('app.request_id', true), '');
BEGIN
  INSERT INTO aud_event (category, action, actor_type, actor_id, actor_name, entity_type, entity_id,
                         matter_id, client_id, summary, after_data, request_id)
  VALUES ('business', p_event, 'client', p_ctx.user_id, p_ctx.user_name, p_entity_type, p_entity_id,
          p_matter_id, p_ctx.client_id, p_summary, p_data, v_request);

  INSERT INTO sys_outbox (module, aggregate_type, aggregate_id, event_type, payload, actor_id, request_id)
  VALUES ('portal', p_entity_type, p_entity_id, p_event,
          coalesce(p_data, '{}'::jsonb) || jsonb_build_object('client_id', p_ctx.client_id,
                                                              'matter_id', p_matter_id,
                                                              'membership_id', p_ctx.membership_id),
          p_ctx.user_id, v_request);
END $$;

CREATE FUNCTION ptl_setting_bool(p_namespace text, p_key text, p_default boolean)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path FROM CURRENT AS $$
  SELECT coalesce((SELECT (s.value)::boolean FROM cfg_setting s
                   WHERE s.namespace = p_namespace AND s.setting_key = p_key), p_default)
$$;

-- ---------------------------------------------------------------------------
-- Extra read views used by portal screens (security barriers)
-- ---------------------------------------------------------------------------

-- Branding for sign-in and every portal page (no firm_id, no region).
CREATE VIEW ptl_v_branding AS
  SELECT name, tagline, logo_ref, accent_color, portal_welcome, timezone, locale, date_format
  FROM firm_profile;

-- Organisations the user can switch to (#portal-home "Switch organisation").
CREATE VIEW ptl_v_my_organisations WITH (security_barrier = true) AS
  SELECT m.client_id, c.display_name, m.portal_role
  FROM ptl_membership m
  JOIN crm_client c ON c.id = m.client_id
  WHERE m.user_id = ptl_session_user()
    AND m.status = 'active';

CREATE VIEW ptl_v_profile WITH (security_barrier = true) AS
  SELECT u.id, u.full_name, u.email, u.phone, u.locale, u.timezone
  FROM iam_user u
  WHERE u.id = ptl_session_user();

-- Policy values the portal UI needs: upload limits, always-email events, portal rules.
CREATE VIEW ptl_v_policy AS
  SELECT s.namespace, s.setting_key, s.value
  FROM cfg_setting s
  WHERE s.namespace IN ('portal', 'upload')
     OR (s.namespace = 'notifications' AND s.setting_key = 'always_email');

CREATE VIEW ptl_v_preferences WITH (security_barrier = true) AS
  SELECT p.event_type, p.channel, p.enabled
  FROM ntf_preference p
  WHERE p.user_id = ptl_session_user();

-- Lawyer and relationship-partner contact. Email and phone only when the firm
-- allows it (FAQ Q97, setting portal.show_lawyer_contact).
CREATE VIEW ptl_v_matter_contacts WITH (security_barrier = true) AS
  WITH s AS (SELECT coalesce((SELECT (c.value)::boolean FROM cfg_setting c
                              WHERE c.namespace = 'portal' AND c.setting_key = 'show_lawyer_contact'), false) AS show)
  SELECT mm.id AS matter_id, 'lead'::text AS contact_role, u.full_name, u.designation,
         CASE WHEN s.show THEN u.email END AS email,
         CASE WHEN s.show THEN u.phone END AS phone
  FROM ptl_v_my_matters mm
  JOIN mat_matter m ON m.id = mm.id
  JOIN iam_user u ON u.id = m.lead_user_id
  CROSS JOIN s
  UNION ALL
  SELECT NULL::uuid, 'relationship_partner', u.full_name, u.designation,
         CASE WHEN s.show THEN u.email END,
         CASE WHEN s.show THEN u.phone END
  FROM ptl_membership pm
  JOIN crm_client c ON c.id = pm.client_id
  JOIN iam_user u ON u.id = c.relationship_partner_id
  CROSS JOIN s
  WHERE pm.id = ptl_session_membership();

-- Conversations: the user's own threads; a client admin sees every thread of the organisation.
CREATE VIEW ptl_v_threads WITH (security_barrier = true) AS
  SELECT t.id, t.matter_id, t.kind, t.subject, t.status, t.last_message_at, t.created_at
  FROM msg_thread t
  JOIN ptl_membership pm ON pm.id = ptl_session_membership() AND pm.client_id = t.client_id
  WHERE (t.matter_id IS NULL OR t.matter_id IN (SELECT id FROM ptl_v_my_matters))
    AND (pm.portal_role = 'client_admin'
         OR EXISTS (SELECT 1 FROM msg_participant p
                    WHERE p.thread_id = t.id AND p.user_id = pm.user_id AND p.left_at IS NULL));

CREATE VIEW ptl_v_messages WITH (security_barrier = true) AS
  SELECT msg.id, msg.thread_id, msg.sender_side, u.full_name AS sender_name, msg.body,
         -- only attachments the user may open; ids of other documents never leave
         ARRAY(SELECT x FROM unnest(msg.attachments) AS x WHERE x IN (SELECT id FROM ptl_v_documents)) AS attachments,
         msg.sent_at,
         EXISTS (SELECT 1 FROM msg_receipt r
                 WHERE r.message_id = msg.id
                   AND r.user_id = nullif(current_setting('app.user_id', true), '')::uuid) AS read_by_me
  FROM msg_message msg
  JOIN ptl_v_threads t ON t.id = msg.thread_id
  LEFT JOIN iam_user u ON u.id = msg.sender_id
  WHERE msg.withdrawn_at IS NULL;

CREATE VIEW ptl_v_notifications WITH (security_barrier = true) AS
  SELECT n.id, n.created_at, n.event_type, n.severity, n.title, n.body,
         n.linked_type, n.linked_id, n.read_at
  FROM ntf_notification n
  WHERE n.recipient_id = ptl_session_user()
    AND n.audience = 'client'
    AND n.channel = 'in_app'
    AND n.status <> 'cancelled';

-- Colleagues (client admin only). Matter counts include only matters the admin
-- can see, so restricted matters are never counted (SEC-AUTH-010).
CREATE VIEW ptl_v_colleagues WITH (security_barrier = true) AS
  SELECT m.id AS membership_id, u.full_name, u.email, m.portal_role, m.status, m.created_at,
         (SELECT count(*) FROM ptl_matter_access a
          WHERE a.membership_id = m.id AND a.revoked_at IS NULL
            AND a.matter_id IN (SELECT id FROM ptl_v_my_matters)) AS matter_count
  FROM ptl_membership m
  JOIN iam_user u ON u.id = m.user_id
  JOIN ptl_membership me ON me.id = ptl_session_membership() AND me.portal_role = 'client_admin'
  WHERE m.client_id = me.client_id
    AND m.status <> 'removed';

-- ---------------------------------------------------------------------------
-- Client actions (#portal-action, -ack, -approve, -answer)
-- ---------------------------------------------------------------------------

-- Optional "Viewed" event (SRS §6.2). Idempotent.
CREATE FUNCTION ptl_mark_action_viewed(p_action_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context := ptl_require_context();
BEGIN
  IF NOT EXISTS (SELECT 1 FROM ptl_v_actions WHERE id = p_action_id) THEN
    PERFORM ptl_deny();
  END IF;
  UPDATE ptl_client_action
     SET status = 'viewed', viewed_at = now(), updated_by = v.user_id
   WHERE id = p_action_id AND status = 'sent';
END $$;

-- Acknowledge, approve / ask for changes, or answer questions.
-- Uploads use ptl_submit_upload().
CREATE FUNCTION ptl_respond_action(p_action_id uuid, p_response text,
                                   p_body jsonb DEFAULT NULL, p_version_seen jsonb DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v        ptl_context := ptl_require_context();
  a        ptl_client_action%ROWTYPE;
  v_id     uuid;
  v_status text;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM ptl_v_actions WHERE id = p_action_id) THEN
    PERFORM ptl_deny();
  END IF;
  SELECT * INTO a FROM ptl_client_action WHERE id = p_action_id FOR UPDATE;

  IF a.status NOT IN ('sent', 'viewed') THEN
    RAISE EXCEPTION 'This request is no longer open' USING ERRCODE = 'object_not_in_prerequisite_state';
  END IF;
  IF NOT (   (a.action_type = 'acknowledge' AND p_response = 'acknowledged')
          OR (a.action_type = 'approve'     AND p_response IN ('approved', 'changes_requested'))
          OR (a.action_type = 'answer'      AND p_response = 'answer')) THEN
    RAISE EXCEPTION 'This response does not fit the request'
      USING ERRCODE = 'invalid_parameter_value',
            HINT = 'Upload requests use ptl_submit_upload()';
  END IF;
  IF p_response = 'changes_requested' AND coalesce(btrim(p_body ->> 'comment'), '') = '' THEN
    RAISE EXCEPTION 'Say what should change' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF p_response = 'answer' AND (p_body IS NULL OR p_body IN ('{}'::jsonb, '[]'::jsonb)) THEN
    RAISE EXCEPTION 'Answer the questions first' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  -- "The decision, the version seen and the time are recorded" (#portal-approve).
  IF p_response IN ('approved', 'changes_requested') AND coalesce(p_version_seen, a.subject_ref) IS NULL THEN
    RAISE EXCEPTION 'The version you read is missing' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  INSERT INTO ptl_action_response (action_id, responder_id, response_type, body, version_seen)
  VALUES (a.id, v.user_id, p_response, p_body, coalesce(p_version_seen, a.subject_ref))
  RETURNING id INTO v_id;

  -- A read confirmation completes the request; everything else waits for the lawyer.
  v_status := CASE p_response WHEN 'acknowledged' THEN 'completed' ELSE 'responded' END;
  UPDATE ptl_client_action
     SET status       = v_status,
         responded_at = now(),
         viewed_at    = coalesce(viewed_at, now()),
         completed_at = CASE WHEN v_status = 'completed' THEN now() END,
         updated_by   = v.user_id
   WHERE id = a.id;

  PERFORM ptl_log(v, 'client_action.responded', 'client_action', a.id, a.matter_id,
                  v.user_name || ' responded to ' || a.action_no || ': ' || p_response,
                  jsonb_build_object('response_id', v_id, 'response_type', p_response,
                                     'requested_by', a.requested_by));
  RETURN v_id;
END $$;

-- ---------------------------------------------------------------------------
-- Upload (#portal-upload → #portal-sent)
-- The portal API streams the file to the firm bucket under a quarantine prefix,
-- computes SHA-256, then calls this. The document stays Internal and
-- "scanning"/"received" until the scanner and a lawyer verify it (FR-071,
-- DATA-006). The client still sees their own upload and its status.
-- Same user + same file + same request → returns the existing document (ERR-007).
-- ---------------------------------------------------------------------------
CREATE FUNCTION ptl_submit_upload(
  p_action_id         uuid,
  p_matter_id         uuid,
  p_title             text,
  p_storage_ref       text,
  p_storage_region    text,
  p_key_ref           text,
  p_original_filename text,
  p_mime_type         text,
  p_size_bytes        bigint,
  p_checksum_sha256   text,
  p_note              text DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v        ptl_context := ptl_require_context();
  a        ptl_client_action%ROWTYPE;
  v_matter uuid := p_matter_id;
  v_limits jsonb;
  v_ext    text := lower(substring(p_original_filename FROM '\.([A-Za-z0-9]+)$'));
  v_type   text;
  v_doc    uuid;
  v_ver    uuid;
BEGIN
  -- Where does the file belong?
  IF p_action_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM ptl_v_actions WHERE id = p_action_id) THEN
      PERFORM ptl_deny();
    END IF;
    SELECT * INTO a FROM ptl_client_action WHERE id = p_action_id FOR UPDATE;
    IF a.action_type <> 'upload' OR a.status NOT IN ('sent', 'viewed', 'responded') THEN
      RAISE EXCEPTION 'This request does not accept uploads now' USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    IF p_matter_id IS NOT NULL AND p_matter_id IS DISTINCT FROM a.matter_id THEN
      PERFORM ptl_deny();
    END IF;
    v_matter := a.matter_id;
  ELSIF v_matter IS NULL OR NOT EXISTS (SELECT 1 FROM ptl_v_my_matters WHERE id = v_matter) THEN
    PERFORM ptl_deny();
  END IF;

  -- File checks (NFR-017 limits from Settings; ERR-003 safe reasons).
  SELECT s.value INTO v_limits FROM cfg_setting s WHERE s.namespace = 'upload' AND s.setting_key = 'limits';
  IF v_limits IS NULL THEN
    RAISE EXCEPTION 'Uploads are not configured' USING ERRCODE = 'object_not_in_prerequisite_state';
  END IF;
  IF v_ext IS NULL OR NOT ((v_limits -> 'types') ? v_ext) THEN
    RAISE EXCEPTION 'This file type is not accepted' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF p_size_bytes IS NULL OR p_size_bytes <= 0
     OR p_size_bytes > (v_limits ->> 'max_mb')::bigint * 1024 * 1024 THEN
    RAISE EXCEPTION 'This file is too large' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF p_checksum_sha256 IS NULL OR p_checksum_sha256 !~ '^[0-9a-f]{64}$' THEN
    RAISE EXCEPTION 'File checksum is missing or invalid' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF p_storage_ref IS NULL OR p_storage_region IS NULL OR p_key_ref IS NULL THEN
    RAISE EXCEPTION 'File storage details are missing' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  -- Retry of the same upload: return what we already have.
  SELECT d.id INTO v_doc
  FROM doc_document d
  JOIN doc_version dv ON dv.document_id = d.id
  WHERE d.source = 'client_portal'
    AND d.context_id = coalesce(p_action_id, v_matter)
    AND dv.uploaded_by = v.user_id
    AND dv.checksum_sha256 = p_checksum_sha256
    AND d.archived_at IS NULL
  LIMIT 1;
  IF v_doc IS NOT NULL THEN
    RETURN v_doc;
  END IF;

  -- The object must be new: a caller cannot attach a file that already backs
  -- another document (stops pointing the portal at someone else's file).
  IF EXISTS (SELECT 1 FROM doc_version WHERE storage_ref = p_storage_ref) THEN
    PERFORM ptl_deny();
  END IF;

  -- Document type comes from the request's expected document, if any.
  IF p_action_id IS NOT NULL THEN
    SELECT r.document_type INTO v_type
    FROM doc_requirement r WHERE r.client_action_id = p_action_id
    ORDER BY r.created_at LIMIT 1;
  END IF;

  INSERT INTO doc_document (title, document_type, context_type, context_id, matter_id, client_id,
                            visibility, status, source, created_by, updated_by)
  VALUES (coalesce(nullif(btrim(p_title), ''), p_original_filename), v_type,
          CASE WHEN p_action_id IS NULL THEN 'matter' ELSE 'client_action' END,
          coalesce(p_action_id, v_matter), v_matter, v.client_id,
          'internal', 'scanning', 'client_portal', v.user_id, v.user_id)
  RETURNING id INTO v_doc;

  INSERT INTO doc_version (document_id, version_no, storage_ref, storage_region, key_ref, original_filename,
                           mime_type, size_bytes, checksum_sha256, uploaded_by, uploader_type, change_note)
  VALUES (v_doc, 1, p_storage_ref, p_storage_region, p_key_ref, p_original_filename,
          coalesce(nullif(p_mime_type, ''), 'application/octet-stream'), p_size_bytes, p_checksum_sha256,
          v.user_id, 'client', p_note)
  RETURNING id INTO v_ver;

  UPDATE doc_document SET current_version_id = v_ver WHERE id = v_doc;

  IF p_action_id IS NOT NULL THEN
    INSERT INTO ptl_action_response (action_id, responder_id, response_type, body, document_id)
    VALUES (p_action_id, v.user_id, 'upload',
            CASE WHEN p_note IS NOT NULL THEN jsonb_build_object('note', p_note) END, v_doc);

    UPDATE ptl_client_action
       SET status = 'responded', responded_at = now(), viewed_at = coalesce(viewed_at, now()),
           updated_by = v.user_id
     WHERE id = p_action_id;

    -- Expected document on the matter moves to Received (FAQ Q60). The lawyer
    -- still verifies, and re-links if several files answer one request.
    UPDATE doc_requirement
       SET status = 'received', document_id = v_doc, updated_by = v.user_id
     WHERE client_action_id = p_action_id
       AND status IN ('missing', 'requested', 'revision_required');
  END IF;

  PERFORM ptl_log(v, 'document.uploaded_by_client', 'document', v_doc, v_matter,
                  v.user_name || ' uploaded ' || p_original_filename,
                  jsonb_build_object('version_id', v_ver, 'action_id', p_action_id,
                                     'size_bytes', p_size_bytes, 'scan', 'pending'));
  RETURN v_doc;
END $$;

-- ---------------------------------------------------------------------------
-- Messages (#portal-messages), call requests (dlg-p-call)
-- ---------------------------------------------------------------------------

-- New conversation when p_thread_id is NULL (subject required), else a reply.
-- Attachments must be documents the user can already see in the portal.
CREATE FUNCTION ptl_send_message(p_thread_id uuid, p_body text, p_attachments uuid[] DEFAULT '{}',
                                 p_matter_id uuid DEFAULT NULL, p_subject text DEFAULT NULL)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v      ptl_context := ptl_require_context();
  t      msg_thread%ROWTYPE;
  v_msg  uuid;
  v_firm uuid;
BEGIN
  IF coalesce(btrim(p_body), '') = '' OR length(p_body) > 10000 THEN
    RAISE EXCEPTION 'Write a message of up to 10,000 characters' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF EXISTS (SELECT 1 FROM unnest(coalesce(p_attachments, '{}'::uuid[])) AS x (id)
             WHERE x.id NOT IN (SELECT id FROM ptl_v_documents)) THEN
    PERFORM ptl_deny();
  END IF;

  IF p_thread_id IS NULL THEN
    IF coalesce(btrim(p_subject), '') = '' THEN
      RAISE EXCEPTION 'Add a subject' USING ERRCODE = 'invalid_parameter_value';
    END IF;
    IF p_matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ptl_v_my_matters WHERE id = p_matter_id) THEN
      PERFORM ptl_deny();
    END IF;

    INSERT INTO msg_thread (client_id, matter_id, subject, created_by)
    VALUES (v.client_id, p_matter_id, btrim(p_subject), v.user_id)
    RETURNING * INTO t;

    -- Firm side: the matter lead, otherwise the client's relationship partner.
    v_firm := coalesce((SELECT m.lead_user_id FROM mat_matter m WHERE m.id = p_matter_id),
                       (SELECT c.relationship_partner_id FROM crm_client c WHERE c.id = v.client_id));
    INSERT INTO msg_participant (thread_id, user_id, side) VALUES (t.id, v.user_id, 'client');
    IF v_firm IS NOT NULL THEN
      INSERT INTO msg_participant (thread_id, user_id, side) VALUES (t.id, v_firm, 'firm');
    END IF;
  ELSE
    SELECT * INTO t FROM msg_thread WHERE id = p_thread_id FOR UPDATE;
    IF NOT FOUND
       OR t.client_id <> v.client_id
       OR (t.matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ptl_v_my_matters WHERE id = t.matter_id)) THEN
      PERFORM ptl_deny();
    END IF;
    IF t.status <> 'open' THEN
      RAISE EXCEPTION 'This conversation is closed; start a new one' USING ERRCODE = 'object_not_in_prerequisite_state';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM msg_participant p
                   WHERE p.thread_id = t.id AND p.user_id = v.user_id AND p.left_at IS NULL) THEN
      IF v.portal_role <> 'client_admin' THEN
        PERFORM ptl_deny();
      END IF;
      INSERT INTO msg_participant (thread_id, user_id, side) VALUES (t.id, v.user_id, 'client')
      ON CONFLICT (thread_id, user_id) DO UPDATE SET left_at = NULL;
    END IF;
  END IF;

  INSERT INTO msg_message (thread_id, sender_id, sender_side, body, attachments)
  VALUES (t.id, v.user_id, 'client', p_body, coalesce(p_attachments, '{}'::uuid[]))
  RETURNING id INTO v_msg;
  INSERT INTO msg_receipt (message_id, user_id) VALUES (v_msg, v.user_id);
  UPDATE msg_thread SET last_message_at = now() WHERE id = t.id;

  -- The audit row records that a message was sent, never its text.
  PERFORM ptl_log(v, 'message.sent_by_client', 'message', v_msg, t.matter_id,
                  v.user_name || ' sent a message',
                  jsonb_build_object('thread_id', t.id, 'attachments', cardinality(coalesce(p_attachments, '{}'::uuid[]))));
  RETURN v_msg;
END $$;

-- "Book a call": a call-request conversation for the lawyer. Returns the thread id.
CREATE FUNCTION ptl_request_call(p_matter_id uuid, p_preferred_time text, p_topic text)
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v_msg    uuid;
  v_thread uuid;
BEGIN
  IF coalesce(btrim(p_topic), '') = '' THEN
    RAISE EXCEPTION 'Say what the call is about' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  v_msg := ptl_send_message(
             NULL,
             'Call request. Preferred time: ' || coalesce(nullif(btrim(p_preferred_time), ''), 'any time')
               || E'\n' || btrim(p_topic),
             '{}'::uuid[],
             p_matter_id,
             'Call request: ' || left(btrim(p_topic), 80));
  SELECT m.thread_id INTO v_thread FROM msg_message m WHERE m.id = v_msg;
  UPDATE msg_thread SET kind = 'call_request' WHERE id = v_thread;
  RETURN v_thread;
END $$;

CREATE FUNCTION ptl_mark_message_read(p_message_id uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context := ptl_require_context();
BEGIN
  IF NOT EXISTS (SELECT 1 FROM ptl_v_messages WHERE id = p_message_id) THEN
    PERFORM ptl_deny();
  END IF;
  INSERT INTO msg_receipt (message_id, user_id) VALUES (p_message_id, v.user_id)
  ON CONFLICT (message_id, user_id) DO NOTHING;
END $$;

-- ---------------------------------------------------------------------------
-- Updates and notifications (#portal-updates)
-- ---------------------------------------------------------------------------

-- Mark one approved update read, or all of them when p_update_id is NULL.
CREATE FUNCTION ptl_mark_updates_read(p_update_id uuid DEFAULT NULL) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context := ptl_require_context();
  n integer;
BEGIN
  IF p_update_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ptl_v_updates WHERE id = p_update_id) THEN
    PERFORM ptl_deny();
  END IF;
  INSERT INTO ptl_update_delivery (update_id, user_id, channel, status, delivered_at, read_at)
  SELECT u.id, v.user_id, 'portal', 'read', now(), now()
  FROM ptl_v_updates u
  WHERE p_update_id IS NULL OR u.id = p_update_id
  ON CONFLICT (update_id, user_id, channel)
  DO UPDATE SET status = 'read', read_at = coalesce(ptl_update_delivery.read_at, now())
  WHERE ptl_update_delivery.read_at IS NULL;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- Mark the user's in-app notifications read (all when p_ids is NULL).
CREATE FUNCTION ptl_mark_notifications_read(p_ids uuid[] DEFAULT NULL) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v_user uuid := ptl_session_user();
  n      integer;
BEGIN
  IF v_user IS NULL THEN
    PERFORM ptl_deny();
  END IF;
  UPDATE ntf_notification
     SET read_at = now(),
         status  = CASE WHEN status = 'sent' THEN 'read' ELSE status END
   WHERE recipient_id = v_user
     AND audience = 'client' AND channel = 'in_app'
     AND read_at IS NULL
     AND (p_ids IS NULL OR id = ANY (p_ids));
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END $$;

-- ---------------------------------------------------------------------------
-- Profile and preferences (#portal-profile)
-- ---------------------------------------------------------------------------

-- Name and phone only; email changes go through the firm.
CREATE FUNCTION ptl_update_profile(p_full_name text, p_phone text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context := ptl_require_context();
BEGIN
  IF p_full_name IS NOT NULL AND btrim(p_full_name) = '' THEN
    RAISE EXCEPTION 'Name cannot be empty' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  UPDATE iam_user
     SET full_name  = coalesce(btrim(p_full_name), full_name),
         phone      = nullif(btrim(p_phone), ''),
         updated_by = v.user_id
   WHERE id = v.user_id;
  PERFORM ptl_log(v, 'portal.profile_updated', 'user', v.user_id, NULL, v.user_name || ' updated their profile');
END $$;

-- Preferences within firm policy (FR-072): legal notices and hearing dates
-- always also go by email, so email cannot be switched off for them.
CREATE FUNCTION ptl_set_notification_preference(p_event_type text, p_channel text, p_enabled boolean)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v_user uuid := ptl_session_user();
BEGIN
  IF v_user IS NULL THEN
    PERFORM ptl_deny();
  END IF;
  IF p_channel NOT IN ('in_app', 'email') THEN
    RAISE EXCEPTION 'Channel must be in_app or email' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF NOT p_enabled AND p_channel = 'email' AND EXISTS (
       SELECT 1
       FROM cfg_setting s, jsonb_array_elements_text(s.value) AS e (code)
       WHERE s.namespace = 'notifications' AND s.setting_key = 'always_email' AND e.code = p_event_type) THEN
    RAISE EXCEPTION 'Legal notices and hearing dates always come by email' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  INSERT INTO ntf_preference (user_id, event_type, channel, enabled)
  VALUES (v_user, p_event_type, p_channel, p_enabled)
  ON CONFLICT (user_id, event_type, channel)
  DO UPDATE SET enabled = EXCLUDED.enabled, updated_at = now();
END $$;

-- ---------------------------------------------------------------------------
-- Colleagues (#portal-users, client admin only, FR-069)
-- ---------------------------------------------------------------------------

-- Invite a colleague as client user with access to selected matters. If the
-- firm requires approval (portal.client_user_needs_firm_approval) the
-- membership waits for the firm; the invite email is sent by the worker once
-- the membership is active (outbox event portal.colleague_invited).
CREATE FUNCTION ptl_invite_colleague(p_email text, p_full_name text, p_matter_ids uuid[] DEFAULT '{}')
RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v          ptl_context := ptl_require_admin();
  v_email    text := lower(btrim(p_email));
  v_user     iam_user%ROWTYPE;
  v_found    boolean;
  v_approval boolean;
  v_member   uuid;
  v_contact  uuid;
BEGIN
  IF NOT ptl_setting_bool('portal', 'client_admin_can_invite', false) THEN
    RAISE EXCEPTION 'Your firm manages portal access; ask your lawyer' USING ERRCODE = 'insufficient_privilege';
  END IF;
  IF v_email IS NULL OR v_email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' THEN
    RAISE EXCEPTION 'Enter a valid email address' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF coalesce(btrim(p_full_name), '') = '' THEN
    RAISE EXCEPTION 'Enter the colleague''s name' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF EXISTS (SELECT 1 FROM unnest(coalesce(p_matter_ids, '{}'::uuid[])) AS x (id)
             WHERE x.id NOT IN (SELECT id FROM ptl_v_my_matters)) THEN
    PERFORM ptl_deny();
  END IF;

  SELECT * INTO v_user FROM iam_user WHERE lower(email) = v_email;
  v_found := FOUND;
  -- Never reveal that the address belongs to firm staff or a disabled account.
  IF v_found AND (v_user.user_type <> 'client' OR v_user.status = 'disabled') THEN
    RAISE EXCEPTION 'This email cannot be invited here; ask your lawyer' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  IF NOT v_found THEN
    INSERT INTO iam_user (user_type, status, full_name, email, created_by, updated_by)
    VALUES ('client', 'invited', btrim(p_full_name), v_email, v.user_id, v.user_id)
    RETURNING * INTO v_user;
  END IF;

  IF EXISTS (SELECT 1 FROM ptl_membership
             WHERE user_id = v_user.id AND client_id = v.client_id AND status <> 'removed') THEN
    RAISE EXCEPTION 'This person already has access or is waiting for approval'
      USING ERRCODE = 'unique_violation';
  END IF;

  v_approval := ptl_setting_bool('portal', 'client_user_needs_firm_approval', true);
  SELECT c.id INTO v_contact
  FROM crm_contact c
  WHERE c.client_id = v.client_id AND lower(c.email) = v_email AND c.status = 'active'
  LIMIT 1;

  INSERT INTO ptl_membership (user_id, client_id, contact_id, portal_role, matter_scope, status,
                              invited_by, invited_by_type, approved_by, approved_at, updated_by)
  VALUES (v_user.id, v.client_id, v_contact, 'client_user', 'selected',
          CASE WHEN v_approval THEN 'pending_firm_approval' ELSE 'active' END,
          v.user_id, 'client_admin',
          CASE WHEN v_approval THEN NULL ELSE v.user_id END,
          CASE WHEN v_approval THEN NULL ELSE now() END,
          v.user_id)
  RETURNING id INTO v_member;

  INSERT INTO ptl_matter_access (membership_id, matter_id, granted_by)
  SELECT v_member, x.id, v.user_id
  FROM (SELECT DISTINCT unnest(coalesce(p_matter_ids, '{}'::uuid[])) AS id) AS x;

  PERFORM ptl_log(v, 'portal.colleague_invited', 'portal_membership', v_member, NULL,
                  v.user_name || ' invited ' || v_email,
                  jsonb_build_object('invited_user_id', v_user.id,
                                     'needs_firm_approval', v_approval,
                                     'matter_ids', to_jsonb(coalesce(p_matter_ids, '{}'::uuid[]))));
  RETURN v_member;
END $$;

-- Set exactly which of the admin's visible matters a colleague can see.
-- Access to matters the admin cannot see is left untouched.
CREATE FUNCTION ptl_set_colleague_matters(p_membership_id uuid, p_matter_ids uuid[])
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context := ptl_require_admin();
  t ptl_membership%ROWTYPE;
BEGIN
  SELECT * INTO t FROM ptl_membership
  WHERE id = p_membership_id AND client_id = v.client_id AND status <> 'removed'
  FOR UPDATE;
  IF NOT FOUND OR t.portal_role <> 'client_user' THEN
    PERFORM ptl_deny();
  END IF;
  IF EXISTS (SELECT 1 FROM unnest(coalesce(p_matter_ids, '{}'::uuid[])) AS x (id)
             WHERE x.id NOT IN (SELECT id FROM ptl_v_my_matters)) THEN
    PERFORM ptl_deny();
  END IF;

  UPDATE ptl_matter_access a
     SET revoked_at = now(), revoked_by = v.user_id
   WHERE a.membership_id = t.id
     AND a.revoked_at IS NULL
     AND a.matter_id IN (SELECT id FROM ptl_v_my_matters)
     AND NOT (a.matter_id = ANY (coalesce(p_matter_ids, '{}'::uuid[])));

  INSERT INTO ptl_matter_access (membership_id, matter_id, granted_by)
  SELECT t.id, x.id, v.user_id
  FROM (SELECT DISTINCT unnest(coalesce(p_matter_ids, '{}'::uuid[])) AS id) AS x
  ON CONFLICT (membership_id, matter_id)
  DO UPDATE SET revoked_at = NULL, revoked_by = NULL,
                granted_by = EXCLUDED.granted_by, granted_at = now()
  WHERE ptl_matter_access.revoked_at IS NOT NULL;

  PERFORM ptl_log(v, 'portal.colleague_access_changed', 'portal_membership', t.id, NULL,
                  v.user_name || ' changed a colleague''s matter access',
                  jsonb_build_object('matter_ids', to_jsonb(coalesce(p_matter_ids, '{}'::uuid[]))));
END $$;

-- Remove a colleague's access to this organisation (history kept).
-- Client admins are removed by the firm, not by another client admin.
CREATE FUNCTION ptl_remove_colleague(p_membership_id uuid, p_reason text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v ptl_context := ptl_require_admin();
  t ptl_membership%ROWTYPE;
BEGIN
  IF coalesce(btrim(p_reason), '') = '' THEN
    RAISE EXCEPTION 'Give a reason' USING ERRCODE = 'invalid_parameter_value';
  END IF;
  SELECT * INTO t FROM ptl_membership
  WHERE id = p_membership_id AND client_id = v.client_id AND status <> 'removed'
  FOR UPDATE;
  IF NOT FOUND OR t.portal_role <> 'client_user' OR t.user_id = v.user_id THEN
    PERFORM ptl_deny();
  END IF;

  UPDATE ptl_membership
     SET status = 'removed', removed_reason = btrim(p_reason), updated_by = v.user_id
   WHERE id = t.id;
  UPDATE ptl_matter_access
     SET revoked_at = now(), revoked_by = v.user_id
   WHERE membership_id = t.id AND revoked_at IS NULL;

  PERFORM ptl_log(v, 'portal.colleague_removed', 'portal_membership', t.id, NULL,
                  v.user_name || ' removed a colleague''s access',
                  jsonb_build_object('removed_user_id', t.user_id, 'reason', btrim(p_reason)));
END $$;
