-- =============================================================================
-- FIRM DATABASE · 15 · Client portal API (everything the portal role may use)
-- -----------------------------------------------------------------------------
-- The portal role has NO table privileges. It may only:
--   * SELECT the ptl_v_* views (13_access.sql and below), and
--   * EXECUTE the public ptl_* procedures below.
-- Views and procedures run as the firm owner (DEFINER). ptl_i_* routines are
-- internal and are never granted.
--
-- Per request the portal API, after authenticating the cookie, runs on its
-- pooled connection:
--   SET ROLE 'firm_acme_portal';  USE firm_acme;
--   SET @app_user_id = UUID_TO_BIN(?), @app_client_id = UUID_TO_BIN(?),
--       @app_session_id = UUID_TO_BIN(?), @app_session_token_hash = ?,  -- SHA-256 hex of the cookie
--       @app_request_id = ?;
--   CALL ptl_respond_action(UUID_TO_BIN(?), 'acknowledged', NULL, NULL, @out);  SELECT BIN_TO_UUID(@out);
-- and RESET CONNECTION before the connection goes back to the pool.
--
-- Each procedure is its own transaction (call it with no transaction open):
-- any error rolls everything back and is re-raised. Errors:
--   42501  Not found, or no access   (same answer for "missing" and "not yours":
--                                     ids and titles never leak, SEC-AUTH-010)
--   22023  invalid input, with a safe message for the screen (ERR-003)
--   55000  the record is no longer in a state that allows this
--   23505  duplicate
-- Lists of ids are JSON arrays of UUID strings: '["0190…", "0190…"]'.
-- Each write records an aud_event row and a sys_outbox event; the notification
-- service tells the lawyer (FR-066, SRS §6.2 "Responded").
-- Requirements: FR-061..072, FR-020, FR-034, FR-038, FR-110, DATA-006, ERR-003, ERR-007.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

DELIMITER $$

-- ---------------------------------------------------------------------------
-- Internal helpers (never granted)
-- ---------------------------------------------------------------------------
CREATE PROCEDURE ptl_i_deny()
  SQL SECURITY DEFINER
BEGIN
  SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'Not found, or no access';
END$$

CREATE PROCEDURE ptl_i_context(OUT o_membership BINARY(16), OUT o_user BINARY(16), OUT o_client BINARY(16),
                               OUT o_role VARCHAR(64), OUT o_name VARCHAR(300))
  READS SQL DATA SQL SECURITY DEFINER
BEGIN
  SET o_membership = NULL;
  SELECT m.id, m.user_id, m.client_id, m.portal_role, u.full_name
    INTO o_membership, o_user, o_client, o_role, o_name
  FROM ptl_membership m
  JOIN iam_user u ON u.id = m.user_id
  WHERE m.id = ptl_i_session_membership();
  IF o_membership IS NULL THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'Not signed in, or no access';
  END IF;
END$$

CREATE FUNCTION ptl_i_setting_bool(p_namespace VARCHAR(64), p_key VARCHAR(64), p_default BOOLEAN) RETURNS BOOLEAN
  READS SQL DATA SQL SECURITY DEFINER
BEGIN
  RETURN COALESCE((SELECT s.value = CAST('true' AS JSON) FROM cfg_setting s
                   WHERE s.namespace = p_namespace AND s.setting_key = p_key), p_default);
END$$

-- Audit row + outbox event for every portal write.
CREATE PROCEDURE ptl_i_log(IN p_membership BINARY(16), IN p_user BINARY(16), IN p_client BINARY(16),
                           IN p_name VARCHAR(300), IN p_event VARCHAR(100), IN p_entity_type VARCHAR(64),
                           IN p_entity_id BINARY(16), IN p_matter_id BINARY(16), IN p_summary TEXT, IN p_data JSON)
  MODIFIES SQL DATA SQL SECURITY DEFINER
BEGIN
  DECLARE v_data JSON DEFAULT COALESCE(p_data, JSON_OBJECT());
  INSERT INTO aud_event (category, action, actor_type, actor_id, actor_name, entity_type, entity_id,
                         matter_id, client_id, summary, after_data, request_id)
  VALUES ('business', p_event, 'client', p_user, p_name, p_entity_type, p_entity_id,
          p_matter_id, p_client, p_summary, v_data, @app_request_id);

  INSERT INTO sys_outbox (module, aggregate_type, aggregate_id, event_type, payload, actor_id, request_id)
  VALUES ('portal', p_entity_type, p_entity_id, p_event,
          JSON_MERGE_PATCH(v_data, JSON_OBJECT('client_id', BIN_TO_UUID(p_client),
                                               'matter_id', BIN_TO_UUID(p_matter_id),
                                               'membership_id', BIN_TO_UUID(p_membership))),
          p_user, @app_request_id);
END$$

-- 1 when every element of a JSON array of UUID strings is a matter the user can see.
CREATE FUNCTION ptl_i_all_my_matters(p_ids JSON) RETURNS BOOLEAN
  READS SQL DATA SQL SECURITY DEFINER
BEGIN
  RETURN NOT EXISTS (
    SELECT 1
    FROM JSON_TABLE(COALESCE(p_ids, JSON_ARRAY()), '$[*]' COLUMNS (mid VARCHAR(36) PATH '$')) AS j
    WHERE CASE WHEN COALESCE(IS_UUID(j.mid), 0) = 0 THEN TRUE
               ELSE UUID_TO_BIN(j.mid) NOT IN (SELECT id FROM ptl_v_my_matters) END);
END$$

DELIMITER ;

-- ---------------------------------------------------------------------------
-- Extra read views used by portal screens
-- ---------------------------------------------------------------------------

-- Branding for the sign-in page and every portal page (no firm_id, no region).
CREATE VIEW ptl_v_branding AS
  SELECT name, tagline, logo_ref, accent_color, portal_welcome, timezone, locale, date_format
  FROM firm_profile;

-- Organisations the user can switch to (#portal-home "Switch organisation").
CREATE VIEW ptl_v_my_organisations AS
  SELECT m.client_id, c.display_name, m.portal_role
  FROM ptl_membership m
  JOIN crm_client c ON c.id = m.client_id
  WHERE m.user_id = ptl_i_session_user()
    AND m.status = 'active';

CREATE VIEW ptl_v_profile AS
  SELECT u.id, u.full_name, u.email, u.phone, u.locale, u.timezone
  FROM iam_user u
  WHERE u.id = ptl_i_session_user();

-- Policy values the portal UI needs: upload limits, always-email events, portal rules.
CREATE VIEW ptl_v_policy AS
  SELECT s.namespace, s.setting_key, s.value
  FROM cfg_setting s
  WHERE s.namespace IN ('portal', 'upload')
     OR (s.namespace = 'notifications' AND s.setting_key = 'always_email');

CREATE VIEW ptl_v_preferences AS
  SELECT p.event_type, p.channel, p.enabled
  FROM ntf_preference p
  WHERE p.user_id = ptl_i_session_user();

-- Lead lawyer per matter and the relationship partner. Email and phone only
-- when the firm allows it (FAQ Q97, setting portal.show_lawyer_contact).
CREATE VIEW ptl_v_matter_contacts AS
  SELECT mm.id AS matter_id, 'lead' AS contact_role, u.full_name, u.designation,
         IF(ptl_i_setting_bool('portal', 'show_lawyer_contact', FALSE), u.email, NULL) AS email,
         IF(ptl_i_setting_bool('portal', 'show_lawyer_contact', FALSE), u.phone, NULL) AS phone
  FROM ptl_v_my_matters mm
  JOIN mat_matter m ON m.id = mm.id
  JOIN iam_user u ON u.id = m.lead_user_id
  UNION ALL
  SELECT NULL, 'relationship_partner', u.full_name, u.designation,
         IF(ptl_i_setting_bool('portal', 'show_lawyer_contact', FALSE), u.email, NULL),
         IF(ptl_i_setting_bool('portal', 'show_lawyer_contact', FALSE), u.phone, NULL)
  FROM ptl_membership pm
  JOIN crm_client c ON c.id = pm.client_id
  JOIN iam_user u ON u.id = c.relationship_partner_id
  WHERE pm.id = ptl_i_session_membership();

-- Conversations: the user's own threads; a client admin sees every thread of the organisation.
CREATE VIEW ptl_v_threads AS
  SELECT t.id, t.matter_id, t.kind, t.subject, t.status, t.last_message_at, t.created_at
  FROM ptl_membership pm
  JOIN msg_thread t ON t.client_id = pm.client_id
  WHERE pm.id = ptl_i_session_membership()
    AND (t.matter_id IS NULL OR t.matter_id IN (SELECT id FROM ptl_v_my_matters))
    AND (pm.portal_role = 'client_admin'
         OR EXISTS (SELECT 1 FROM msg_participant p
                    WHERE p.thread_id = t.id AND p.user_id = pm.user_id AND p.left_at IS NULL));

-- Only attachments the user may open are listed; ids of other documents never leave.
CREATE VIEW ptl_v_messages AS
  SELECT msg.id, msg.thread_id, msg.sender_side, u.full_name AS sender_name, msg.body,
         (SELECT JSON_ARRAYAGG(BIN_TO_UUID(d.id)) FROM ptl_v_documents d
          WHERE JSON_CONTAINS(msg.attachments, JSON_QUOTE(BIN_TO_UUID(d.id)))) AS attachments,
         msg.sent_at,
         EXISTS (SELECT 1 FROM msg_receipt r
                 WHERE r.message_id = msg.id AND r.user_id = ptl_i_session_user()) AS read_by_me
  FROM msg_message msg
  JOIN ptl_v_threads t ON t.id = msg.thread_id
  LEFT JOIN iam_user u ON u.id = msg.sender_id
  WHERE msg.withdrawn_at IS NULL;

CREATE VIEW ptl_v_notifications AS
  SELECT n.id, n.created_at, n.event_type, n.severity, n.title, n.body,
         n.linked_type, n.linked_id, n.read_at
  FROM ntf_notification n
  WHERE n.recipient_id = ptl_i_session_user()
    AND n.audience = 'client'
    AND n.channel = 'in_app'
    AND n.status <> 'cancelled';

-- Colleagues (client admin only). Matter counts include only matters the admin
-- can see, so restricted matters are never counted (SEC-AUTH-010).
CREATE VIEW ptl_v_colleagues AS
  SELECT m.id AS membership_id, u.full_name, u.email, m.portal_role, m.status, m.created_at,
         (SELECT COUNT(*) FROM ptl_matter_access a
          WHERE a.membership_id = m.id AND a.revoked_at IS NULL
            AND a.matter_id IN (SELECT id FROM ptl_v_my_matters)) AS matter_count
  FROM ptl_membership me
  JOIN ptl_membership m ON m.client_id = me.client_id
  JOIN iam_user u ON u.id = m.user_id
  WHERE me.id = ptl_i_session_membership()
    AND me.portal_role = 'client_admin'
    AND m.status <> 'removed';

DELIMITER $$

-- ---------------------------------------------------------------------------
-- Client actions (#portal-action, -ack, -approve, -answer)
-- ---------------------------------------------------------------------------

-- Optional "Viewed" event (SRS §6.2). Idempotent.
CREATE PROCEDURE ptl_mark_action_viewed(IN p_action_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client BINARY(16);
  DECLARE v_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF NOT EXISTS (SELECT 1 FROM ptl_v_actions WHERE id = p_action_id) THEN
    CALL ptl_i_deny();
  END IF;
  UPDATE ptl_client_action
     SET status = 'viewed', viewed_at = NOW(6), updated_by = v_user
   WHERE id = p_action_id AND status = 'sent';
  COMMIT;
END$$

-- Acknowledge, approve / ask for changes, or answer questions.
-- p_response: 'acknowledged' | 'approved' | 'changes_requested' | 'answer'.
-- Uploads use ptl_submit_upload.
CREATE PROCEDURE ptl_respond_action(IN p_action_id BINARY(16), IN p_response VARCHAR(64),
                                    IN p_body JSON, IN p_version_seen JSON, OUT o_response_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client, v_matter, v_requested_by BINARY(16);
  DECLARE v_role, v_type, v_status, v_new_status VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE v_no VARCHAR(100);
  DECLARE v_subject JSON;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF NOT EXISTS (SELECT 1 FROM ptl_v_actions WHERE id = p_action_id) THEN
    CALL ptl_i_deny();
  END IF;
  SELECT action_type, status, matter_id, action_no, subject_ref, requested_by
    INTO v_type, v_status, v_matter, v_no, v_subject, v_requested_by
  FROM ptl_client_action WHERE id = p_action_id FOR UPDATE;

  IF v_status NOT IN ('sent', 'viewed') THEN
    SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'This request is no longer open';
  END IF;
  IF NOT ((v_type = 'acknowledge' AND p_response = 'acknowledged')
       OR (v_type = 'approve'     AND p_response IN ('approved', 'changes_requested'))
       OR (v_type = 'answer'      AND p_response = 'answer')) THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'This response does not fit the request';
  END IF;
  IF p_response = 'changes_requested'
     AND COALESCE(TRIM(JSON_UNQUOTE(JSON_EXTRACT(p_body, '$.comment'))), '') = '' THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Say what should change';
  END IF;
  IF p_response = 'answer' AND COALESCE(JSON_LENGTH(p_body), 0) = 0 THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Answer the questions first';
  END IF;
  -- "The decision, the version seen and the time are recorded" (#portal-approve).
  -- The portal must send the version the client actually had on screen: the
  -- request's subject may have changed since the page was loaded.
  IF p_response IN ('approved', 'changes_requested') AND p_version_seen IS NULL THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'The version you read is missing; reload the page';
  END IF;
  IF p_response IN ('approved', 'changes_requested') AND NOT (p_version_seen <=> v_subject) THEN
    SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'The document changed since you opened it; read the new version first';
  END IF;

  SET o_response_id = sys_uuid_v7();
  INSERT INTO ptl_action_response (id, action_id, responder_id, response_type, body, version_seen)
  VALUES (o_response_id, p_action_id, v_user, p_response, p_body, COALESCE(p_version_seen, v_subject));

  -- A read confirmation completes the request; everything else waits for the lawyer.
  SET v_new_status = IF(p_response = 'acknowledged', 'completed', 'responded');
  UPDATE ptl_client_action
     SET status       = v_new_status,
         responded_at = NOW(6),
         viewed_at    = COALESCE(viewed_at, NOW(6)),
         completed_at = IF(v_new_status = 'completed', NOW(6), NULL),
         updated_by   = v_user
   WHERE id = p_action_id;

  CALL ptl_i_log(v_member, v_user, v_client, v_name, 'client_action.responded', 'client_action', p_action_id, v_matter,
                 CONCAT(v_name, ' responded to ', v_no, ': ', p_response),
                 JSON_OBJECT('response_id', BIN_TO_UUID(o_response_id), 'response_type', p_response,
                             'requested_by', BIN_TO_UUID(v_requested_by)));
  COMMIT;
END$$

-- ---------------------------------------------------------------------------
-- Upload (#portal-upload -> #portal-sent)
-- The portal API streams the file to the firm bucket under a quarantine prefix,
-- computes SHA-256, then calls this. The document stays Internal and
-- "scanning" until the scanner and a lawyer verify it (FR-071, DATA-006); the
-- client still sees their own upload and its status.
-- Same user + same file + same request -> returns the existing document (ERR-007).
-- ---------------------------------------------------------------------------
CREATE PROCEDURE ptl_submit_upload(
  IN  p_action_id         BINARY(16),
  IN  p_matter_id         BINARY(16),
  IN  p_title             VARCHAR(300),
  IN  p_storage_ref       VARCHAR(255),
  IN  p_storage_region    VARCHAR(255),
  IN  p_key_ref           VARCHAR(255),
  IN  p_original_filename VARCHAR(255),
  IN  p_mime_type         VARCHAR(255),
  IN  p_size_bytes        BIGINT,
  IN  p_checksum_sha256   VARCHAR(64),
  IN  p_note              TEXT,
  OUT o_document_id       BINARY(16))
  SQL SECURITY DEFINER
proc: BEGIN
  DECLARE v_member, v_user, v_client, v_matter, v_doc, v_ver, v_resp BINARY(16);
  DECLARE v_role, v_type, v_status, v_doc_type VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE v_ext VARCHAR(255);
  DECLARE v_limits JSON;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  SET v_matter = p_matter_id;

  -- Where does the file belong?
  IF p_action_id IS NOT NULL THEN
    IF NOT EXISTS (SELECT 1 FROM ptl_v_actions WHERE id = p_action_id) THEN
      CALL ptl_i_deny();
    END IF;
    SELECT action_type, status, matter_id INTO v_type, v_status, v_matter
    FROM ptl_client_action WHERE id = p_action_id FOR UPDATE;
    IF v_type <> 'upload' OR v_status NOT IN ('sent', 'viewed', 'responded') THEN
      SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'This request does not accept uploads now';
    END IF;
    IF p_matter_id IS NOT NULL AND NOT (p_matter_id <=> v_matter) THEN
      CALL ptl_i_deny();
    END IF;
  ELSEIF v_matter IS NULL OR NOT EXISTS (SELECT 1 FROM ptl_v_my_matters WHERE id = v_matter) THEN
    CALL ptl_i_deny();
  END IF;

  -- File checks (NFR-017 limits from Settings; ERR-003 safe reasons).
  SELECT s.value INTO v_limits FROM cfg_setting s WHERE s.namespace = 'upload' AND s.setting_key = 'limits';
  IF v_limits IS NULL THEN
    SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'Uploads are not configured';
  END IF;
  SET v_ext = IF(LOCATE('.', p_original_filename) > 0, LOWER(SUBSTRING_INDEX(p_original_filename, '.', -1)), NULL);
  IF v_ext IS NULL OR NOT REGEXP_LIKE(v_ext, '^[a-z0-9]{1,10}$', 'c')
     OR NOT JSON_CONTAINS(JSON_EXTRACT(v_limits, '$.types'), JSON_QUOTE(v_ext)) THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'This file type is not accepted';
  END IF;
  IF p_size_bytes IS NULL OR p_size_bytes <= 0
     OR p_size_bytes > CAST(JSON_EXTRACT(v_limits, '$.max_mb') AS UNSIGNED) * 1024 * 1024 THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'This file is too large';
  END IF;
  IF p_checksum_sha256 IS NULL OR NOT REGEXP_LIKE(p_checksum_sha256, '^[0-9a-f]{64}$', 'c') THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'File checksum is missing or invalid';
  END IF;
  IF p_storage_ref IS NULL OR p_storage_region IS NULL OR p_key_ref IS NULL THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'File storage details are missing';
  END IF;

  -- Retry of the same upload: return what we already have.
  SELECT d.id INTO v_doc
  FROM doc_document d
  JOIN doc_version dv ON dv.document_id = d.id
  WHERE d.source = 'client_portal'
    AND d.context_id = COALESCE(p_action_id, v_matter)
    AND dv.uploaded_by = v_user
    AND dv.checksum_sha256 = p_checksum_sha256
    AND d.archived_at IS NULL
  LIMIT 1;
  IF v_doc IS NOT NULL THEN
    SET o_document_id = v_doc;
    COMMIT;
    LEAVE proc;
  END IF;

  -- The object must be new: nobody can attach a file that already backs another
  -- document (stops pointing the portal at someone else's file).
  IF EXISTS (SELECT 1 FROM doc_version WHERE storage_ref = p_storage_ref) THEN
    CALL ptl_i_deny();
  END IF;

  -- Document type comes from the request's expected document, if any.
  IF p_action_id IS NOT NULL THEN
    SELECT r.document_type INTO v_doc_type
    FROM doc_requirement r WHERE r.client_action_id = p_action_id
    ORDER BY r.created_at LIMIT 1;
  END IF;

  SET v_doc = sys_uuid_v7(), v_ver = sys_uuid_v7();
  INSERT INTO doc_document (id, title, document_type, context_type, context_id, matter_id, client_id,
                            visibility, status, source, created_by, updated_by)
  VALUES (v_doc, COALESCE(NULLIF(TRIM(p_title), ''), p_original_filename), v_doc_type,
          IF(p_action_id IS NULL, 'matter', 'client_action'),
          COALESCE(p_action_id, v_matter), v_matter, v_client,
          'internal', 'scanning', 'client_portal', v_user, v_user);

  INSERT INTO doc_version (id, document_id, version_no, storage_ref, storage_region, key_ref, original_filename,
                           mime_type, size_bytes, checksum_sha256, uploaded_by, uploader_type, change_note)
  VALUES (v_ver, v_doc, 1, p_storage_ref, p_storage_region, p_key_ref, p_original_filename,
          COALESCE(NULLIF(p_mime_type, ''), 'application/octet-stream'), p_size_bytes, p_checksum_sha256,
          v_user, 'client', p_note);

  UPDATE doc_document SET current_version_id = v_ver WHERE id = v_doc;

  IF p_action_id IS NOT NULL THEN
    SET v_resp = sys_uuid_v7();
    INSERT INTO ptl_action_response (id, action_id, responder_id, response_type, body, document_id)
    VALUES (v_resp, p_action_id, v_user, 'upload',
            IF(p_note IS NOT NULL, JSON_OBJECT('note', p_note), NULL), v_doc);

    UPDATE ptl_client_action
       SET status = 'responded', responded_at = NOW(6), viewed_at = COALESCE(viewed_at, NOW(6)),
           updated_by = v_user
     WHERE id = p_action_id;

    -- The expected document on the matter moves to Received (FAQ Q60). The lawyer
    -- still verifies, and re-links if several files answer one request.
    UPDATE doc_requirement
       SET status = 'received', document_id = v_doc, updated_by = v_user
     WHERE client_action_id = p_action_id
       AND status IN ('missing', 'requested', 'revision_required');
  END IF;

  CALL ptl_i_log(v_member, v_user, v_client, v_name, 'document.uploaded_by_client', 'document', v_doc, v_matter,
                 CONCAT(v_name, ' uploaded ', p_original_filename),
                 JSON_OBJECT('version_id', BIN_TO_UUID(v_ver), 'action_id', BIN_TO_UUID(p_action_id),
                             'size_bytes', p_size_bytes, 'scan', 'pending'));
  SET o_document_id = v_doc;
  COMMIT;
END$$

-- ---------------------------------------------------------------------------
-- Messages (#portal-messages), call requests (dlg-p-call)
-- ---------------------------------------------------------------------------

-- Internal: send without opening a transaction. New conversation when
-- p_thread_id is NULL (subject required), else a reply. Attachments must be
-- documents the user can already see in the portal.
CREATE PROCEDURE ptl_i_send_message(IN p_member BINARY(16), IN p_user BINARY(16), IN p_client BINARY(16),
                                    IN p_role VARCHAR(64), IN p_name VARCHAR(300),
                                    IN p_thread_id BINARY(16), IN p_body TEXT, IN p_attachments JSON,
                                    IN p_matter_id BINARY(16), IN p_subject VARCHAR(300),
                                    OUT o_message_id BINARY(16), OUT o_thread_id BINARY(16))
  MODIFIES SQL DATA SQL SECURITY DEFINER
BEGIN
  DECLARE v_firm, v_t_client, v_t_matter BINARY(16);
  DECLARE v_t_status VARCHAR(64);
  DECLARE v_attach JSON DEFAULT COALESCE(p_attachments, JSON_ARRAY());

  IF COALESCE(TRIM(p_body), '') = '' OR CHAR_LENGTH(p_body) > 10000 THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Write a message of up to 10,000 characters';
  END IF;
  IF JSON_TYPE(v_attach) <> 'ARRAY' OR EXISTS (
       SELECT 1 FROM JSON_TABLE(v_attach, '$[*]' COLUMNS (doc VARCHAR(36) PATH '$')) AS j
       WHERE CASE WHEN COALESCE(IS_UUID(j.doc), 0) = 0 THEN TRUE
                  ELSE UUID_TO_BIN(j.doc) NOT IN (SELECT id FROM ptl_v_documents) END) THEN
    CALL ptl_i_deny();
  END IF;

  IF p_thread_id IS NULL THEN
    IF COALESCE(TRIM(p_subject), '') = '' THEN
      SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Add a subject';
    END IF;
    IF p_matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ptl_v_my_matters WHERE id = p_matter_id) THEN
      CALL ptl_i_deny();
    END IF;
    SET o_thread_id = sys_uuid_v7(), v_t_matter = p_matter_id;
    INSERT INTO msg_thread (id, client_id, matter_id, subject, created_by)
    VALUES (o_thread_id, p_client, p_matter_id, TRIM(p_subject), p_user);

    -- Firm side: the matter lead, otherwise the client's relationship partner.
    SET v_firm = COALESCE((SELECT m.lead_user_id FROM mat_matter m WHERE m.id = p_matter_id),
                          (SELECT c.relationship_partner_id FROM crm_client c WHERE c.id = p_client));
    INSERT INTO msg_participant (thread_id, user_id, side) VALUES (o_thread_id, p_user, 'client');
    IF v_firm IS NOT NULL THEN
      INSERT INTO msg_participant (thread_id, user_id, side) VALUES (o_thread_id, v_firm, 'firm');
    END IF;
  ELSE
    SELECT client_id, matter_id, status INTO v_t_client, v_t_matter, v_t_status
    FROM msg_thread WHERE id = p_thread_id FOR UPDATE;
    IF v_t_client IS NULL OR v_t_client <> p_client
       OR (v_t_matter IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ptl_v_my_matters WHERE id = v_t_matter)) THEN
      CALL ptl_i_deny();
    END IF;
    IF v_t_status <> 'open' THEN
      SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'This conversation is closed; start a new one';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM msg_participant p
                   WHERE p.thread_id = p_thread_id AND p.user_id = p_user AND p.left_at IS NULL) THEN
      IF p_role <> 'client_admin' THEN
        CALL ptl_i_deny();
      END IF;
      INSERT INTO msg_participant (thread_id, user_id, side) VALUES (p_thread_id, p_user, 'client')
      ON DUPLICATE KEY UPDATE left_at = NULL;
    END IF;
    SET o_thread_id = p_thread_id;
  END IF;

  SET o_message_id = sys_uuid_v7();
  INSERT INTO msg_message (id, thread_id, sender_id, sender_side, body, attachments)
  VALUES (o_message_id, o_thread_id, p_user, 'client', p_body, v_attach);
  INSERT INTO msg_receipt (message_id, user_id) VALUES (o_message_id, p_user);
  UPDATE msg_thread SET last_message_at = NOW(6) WHERE id = o_thread_id;

  -- The audit row records that a message was sent, never its text.
  CALL ptl_i_log(p_member, p_user, p_client, p_name, 'message.sent_by_client', 'message', o_message_id, v_t_matter,
                 CONCAT(p_name, ' sent a message'),
                 JSON_OBJECT('thread_id', BIN_TO_UUID(o_thread_id), 'attachments', JSON_LENGTH(v_attach)));
END$$

CREATE PROCEDURE ptl_send_message(IN p_thread_id BINARY(16), IN p_body TEXT, IN p_attachments JSON,
                                  IN p_matter_id BINARY(16), IN p_subject VARCHAR(300),
                                  OUT o_message_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client, v_thread BINARY(16);
  DECLARE v_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  CALL ptl_i_send_message(v_member, v_user, v_client, v_role, v_name,
                          p_thread_id, p_body, p_attachments, p_matter_id, p_subject, o_message_id, v_thread);
  COMMIT;
END$$

-- "Book a call": a call-request conversation for the lawyer. Returns the thread id.
CREATE PROCEDURE ptl_request_call(IN p_matter_id BINARY(16), IN p_preferred_time VARCHAR(200), IN p_topic TEXT,
                                  OUT o_thread_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client, v_msg BINARY(16);
  DECLARE v_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF COALESCE(TRIM(p_topic), '') = '' THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Say what the call is about';
  END IF;
  CALL ptl_i_send_message(v_member, v_user, v_client, v_role, v_name, NULL,
                          CONCAT('Call request. Preferred time: ',
                                 COALESCE(NULLIF(TRIM(p_preferred_time), ''), 'any time'), '\n', TRIM(p_topic)),
                          JSON_ARRAY(), p_matter_id, CONCAT('Call request: ', LEFT(TRIM(p_topic), 80)),
                          v_msg, o_thread_id);
  UPDATE msg_thread SET kind = 'call_request' WHERE id = o_thread_id;
  COMMIT;
END$$

CREATE PROCEDURE ptl_mark_message_read(IN p_message_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client BINARY(16);
  DECLARE v_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF NOT EXISTS (SELECT 1 FROM ptl_v_messages WHERE id = p_message_id) THEN
    CALL ptl_i_deny();
  END IF;
  INSERT INTO msg_receipt (message_id, user_id) VALUES (p_message_id, v_user)
  ON DUPLICATE KEY UPDATE read_at = read_at;
  COMMIT;
END$$

-- ---------------------------------------------------------------------------
-- Updates and notifications (#portal-updates)
-- ---------------------------------------------------------------------------

-- Mark one approved update read, or all of them when p_update_id is NULL.
CREATE PROCEDURE ptl_mark_updates_read(IN p_update_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client BINARY(16);
  DECLARE v_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF p_update_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM ptl_v_updates WHERE id = p_update_id) THEN
    CALL ptl_i_deny();
  END IF;
  INSERT INTO ptl_update_delivery (update_id, user_id, channel, status, delivered_at, read_at)
  SELECT u.id, v_user, 'portal', 'read', NOW(6), NOW(6)
  FROM ptl_v_updates u
  WHERE p_update_id IS NULL OR u.id = p_update_id
  ON DUPLICATE KEY UPDATE status = 'read', read_at = COALESCE(ptl_update_delivery.read_at, NOW(6));
  COMMIT;
END$$

-- Mark the user's in-app notifications read; p_ids = JSON array of ids, or NULL for all.
CREATE PROCEDURE ptl_mark_notifications_read(IN p_ids JSON)
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_user BINARY(16) DEFAULT ptl_i_session_user();
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  IF v_user IS NULL THEN
    CALL ptl_i_deny();
  END IF;
  START TRANSACTION;
  UPDATE ntf_notification
     SET read_at = NOW(6),
         status  = IF(status = 'sent', 'read', status)
   WHERE recipient_id = v_user
     AND audience = 'client' AND channel = 'in_app'
     AND read_at IS NULL
     AND (p_ids IS NULL OR BIN_TO_UUID(id) MEMBER OF (p_ids));
  COMMIT;
END$$

-- ---------------------------------------------------------------------------
-- Profile and preferences (#portal-profile)
-- ---------------------------------------------------------------------------

-- Name and phone only; email changes go through the firm.
-- NULL leaves a value as it is; an empty phone clears it.
CREATE PROCEDURE ptl_update_profile(IN p_full_name VARCHAR(300), IN p_phone VARCHAR(40))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client BINARY(16);
  DECLARE v_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF p_full_name IS NOT NULL AND TRIM(p_full_name) = '' THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Name cannot be empty';
  END IF;
  UPDATE iam_user
     SET full_name   = COALESCE(TRIM(p_full_name), full_name),
         phone       = IF(p_phone IS NULL, phone, NULLIF(TRIM(p_phone), '')),
         updated_by  = v_user,
         row_version = row_version + 1
   WHERE id = v_user;
  CALL ptl_i_log(v_member, v_user, v_client, v_name, 'portal.profile_updated', 'user', v_user, NULL,
                 CONCAT(v_name, ' updated their profile'), NULL);
  COMMIT;
END$$

-- Preferences within firm policy (FR-072): legal notices and hearing dates
-- always also go by email, so email cannot be switched off for them.
CREATE PROCEDURE ptl_set_notification_preference(IN p_event_type VARCHAR(100), IN p_channel VARCHAR(64),
                                                 IN p_enabled BOOLEAN)
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_user BINARY(16) DEFAULT ptl_i_session_user();
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  IF v_user IS NULL THEN
    CALL ptl_i_deny();
  END IF;
  IF p_channel IS NULL OR p_channel NOT IN ('in_app', 'email') THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Channel must be in_app or email';
  END IF;
  IF NOT p_enabled AND p_channel = 'email' AND EXISTS (
       SELECT 1 FROM cfg_setting s
       WHERE s.namespace = 'notifications' AND s.setting_key = 'always_email'
         AND JSON_CONTAINS(s.value, JSON_QUOTE(p_event_type))) THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Legal notices and hearing dates always come by email';
  END IF;
  START TRANSACTION;
  INSERT INTO ntf_preference (user_id, event_type, channel, enabled)
  VALUES (v_user, p_event_type, p_channel, p_enabled) AS new
  ON DUPLICATE KEY UPDATE enabled = new.enabled;
  COMMIT;
END$$

-- ---------------------------------------------------------------------------
-- Colleagues (#portal-users, client admin only, FR-069)
-- ---------------------------------------------------------------------------

-- Invite a colleague as client user with access to selected matters
-- (p_matter_ids = JSON array). If the firm requires approval
-- (portal.client_user_needs_firm_approval) the membership waits for the firm;
-- the invite email is sent by the worker once it is active.
CREATE PROCEDURE ptl_invite_colleague(IN p_email VARCHAR(320), IN p_full_name VARCHAR(300), IN p_matter_ids JSON,
                                      OUT o_membership_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client, v_target, v_contact BINARY(16);
  DECLARE v_role, v_t_type, v_t_status VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE v_email VARCHAR(320) DEFAULT LOWER(TRIM(p_email));
  DECLARE v_ids JSON DEFAULT COALESCE(p_matter_ids, JSON_ARRAY());
  DECLARE v_approval BOOLEAN;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF v_role <> 'client_admin' THEN
    CALL ptl_i_deny();
  END IF;
  IF NOT ptl_i_setting_bool('portal', 'client_admin_can_invite', FALSE) THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'Your firm manages portal access; ask your lawyer';
  END IF;
  IF v_email IS NULL OR NOT REGEXP_LIKE(v_email, '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$') THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Enter a valid email address';
  END IF;
  IF COALESCE(TRIM(p_full_name), '') = '' THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Enter the colleague''s name';
  END IF;
  IF JSON_TYPE(v_ids) <> 'ARRAY' OR NOT ptl_i_all_my_matters(v_ids) THEN
    CALL ptl_i_deny();
  END IF;

  SELECT id, user_type, status INTO v_target, v_t_type, v_t_status FROM iam_user WHERE email = v_email;
  -- Never reveal that the address belongs to firm staff or a disabled account.
  IF v_target IS NOT NULL AND (v_t_type <> 'client' OR v_t_status = 'disabled') THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'This email cannot be invited here; ask your lawyer';
  END IF;
  IF v_target IS NOT NULL AND EXISTS (SELECT 1 FROM ptl_membership
                                      WHERE user_id = v_target AND client_id = v_client AND status <> 'removed') THEN
    SIGNAL SQLSTATE '23505' SET MESSAGE_TEXT = 'This person already has access or is waiting for approval';
  END IF;

  IF v_target IS NULL THEN
    SET v_target = sys_uuid_v7();
    INSERT INTO iam_user (id, user_type, status, full_name, email, created_by, updated_by)
    VALUES (v_target, 'client', 'invited', TRIM(p_full_name), v_email, v_user, v_user);
  END IF;

  SET v_approval = ptl_i_setting_bool('portal', 'client_user_needs_firm_approval', TRUE);
  SELECT c.id INTO v_contact
  FROM crm_contact c
  WHERE c.client_id = v_client AND c.email = v_email AND c.status = 'active'
  LIMIT 1;

  SET o_membership_id = sys_uuid_v7();
  INSERT INTO ptl_membership (id, user_id, client_id, contact_id, portal_role, matter_scope, status,
                              invited_by, invited_by_type, approved_by, approved_at, updated_by)
  VALUES (o_membership_id, v_target, v_client, v_contact, 'client_user', 'selected',
          IF(v_approval, 'pending_firm_approval', 'active'),
          v_user, 'client_admin',
          IF(v_approval, NULL, v_user),
          IF(v_approval, NULL, NOW(6)),
          v_user);

  INSERT INTO ptl_matter_access (membership_id, matter_id, granted_by)
  SELECT DISTINCT o_membership_id, UUID_TO_BIN(j.mid), v_user
  FROM JSON_TABLE(v_ids, '$[*]' COLUMNS (mid VARCHAR(36) PATH '$')) AS j;

  CALL ptl_i_log(v_member, v_user, v_client, v_name, 'portal.colleague_invited', 'portal_membership',
                 o_membership_id, NULL, CONCAT(v_name, ' invited ', v_email),
                 JSON_OBJECT('invited_user_id', BIN_TO_UUID(v_target), 'needs_firm_approval', v_approval,
                             'matter_ids', v_ids));
  COMMIT;
END$$

-- Set exactly which of the admin's visible matters a colleague can see.
-- Access to matters the admin cannot see is left untouched.
CREATE PROCEDURE ptl_set_colleague_matters(IN p_membership_id BINARY(16), IN p_matter_ids JSON)
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client, v_t_member BINARY(16);
  DECLARE v_role, v_t_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE v_ids JSON DEFAULT COALESCE(p_matter_ids, JSON_ARRAY());
  DECLARE v_visible JSON;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF v_role <> 'client_admin' THEN
    CALL ptl_i_deny();
  END IF;
  SELECT id, portal_role INTO v_t_member, v_t_role FROM ptl_membership
  WHERE id = p_membership_id AND client_id = v_client AND status <> 'removed'
  FOR UPDATE;
  IF v_t_member IS NULL OR v_t_role <> 'client_user' THEN
    CALL ptl_i_deny();
  END IF;
  IF JSON_TYPE(v_ids) <> 'ARRAY' OR NOT ptl_i_all_my_matters(v_ids) THEN
    CALL ptl_i_deny();
  END IF;

  -- read first: MySQL cannot update a table that the same statement reads (error 1093)
  SELECT COALESCE(JSON_ARRAYAGG(BIN_TO_UUID(id)), JSON_ARRAY()) INTO v_visible FROM ptl_v_my_matters;
  UPDATE ptl_matter_access a
     SET a.revoked_at = NOW(6), a.revoked_by = v_user
   WHERE a.membership_id = v_t_member
     AND a.revoked_at IS NULL
     AND BIN_TO_UUID(a.matter_id) MEMBER OF (v_visible)
     AND NOT (BIN_TO_UUID(a.matter_id) MEMBER OF (v_ids));

  -- A new grant period for each matter without a live one; old periods stay on record.
  INSERT INTO ptl_matter_access (membership_id, matter_id, granted_by)
  SELECT DISTINCT v_t_member, UUID_TO_BIN(j.mid), v_user
  FROM JSON_TABLE(v_ids, '$[*]' COLUMNS (mid VARCHAR(36) PATH '$')) AS j
  WHERE NOT EXISTS (SELECT 1 FROM ptl_matter_access a
                    WHERE a.membership_id = v_t_member AND a.matter_id = UUID_TO_BIN(j.mid)
                      AND a.revoked_at IS NULL);

  CALL ptl_i_log(v_member, v_user, v_client, v_name, 'portal.colleague_access_changed', 'portal_membership',
                 v_t_member, NULL, CONCAT(v_name, ' changed a colleague''s matter access'),
                 JSON_OBJECT('matter_ids', v_ids));
  COMMIT;
END$$

-- Remove a colleague's access to this organisation (history kept).
-- Client admins are removed by the firm, not by another client admin.
CREATE PROCEDURE ptl_remove_colleague(IN p_membership_id BINARY(16), IN p_reason VARCHAR(1000))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_member, v_user, v_client, v_t_member, v_t_user BINARY(16);
  DECLARE v_role, v_t_role VARCHAR(64);
  DECLARE v_name VARCHAR(300);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

  START TRANSACTION;
  CALL ptl_i_context(v_member, v_user, v_client, v_role, v_name);
  IF v_role <> 'client_admin' THEN
    CALL ptl_i_deny();
  END IF;
  IF COALESCE(TRIM(p_reason), '') = '' THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Give a reason';
  END IF;
  SELECT id, user_id, portal_role INTO v_t_member, v_t_user, v_t_role FROM ptl_membership
  WHERE id = p_membership_id AND client_id = v_client AND status <> 'removed'
  FOR UPDATE;
  IF v_t_member IS NULL OR v_t_role <> 'client_user' OR v_t_user = v_user THEN
    CALL ptl_i_deny();
  END IF;

  UPDATE ptl_membership
     SET status = 'removed', removed_reason = TRIM(p_reason), updated_by = v_user, row_version = row_version + 1
   WHERE id = v_t_member;
  UPDATE ptl_matter_access
     SET revoked_at = NOW(6), revoked_by = v_user
   WHERE membership_id = v_t_member AND revoked_at IS NULL;

  CALL ptl_i_log(v_member, v_user, v_client, v_name, 'portal.colleague_removed', 'portal_membership',
                 v_t_member, NULL, CONCAT(v_name, ' removed a colleague''s access'),
                 JSON_OBJECT('removed_user_id', BIN_TO_UUID(v_t_user), 'reason', TRIM(p_reason)));
  COMMIT;
END$$

DELIMITER ;
