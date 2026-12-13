-- =============================================================================
-- FIRM DATABASE · 13 · Access control: ethical walls, explicit grants, portal views
-- Deny by default (SRS 3.2). The API enforces permissions (SEC-AUTH-009); the
-- database adds a second line of defence:
--   * acl_grant: explicit access lists for restricted matters / documents,
--     time-bound external specialists and auditors, and explicit denials.
--   * acl_v_visible_matter / acl_can_see_matter(): one reference implementation
--     of matter scope, reused by search, reports and exports (FR-094, FR-047).
--   * ptl_v_* views: the ONLY objects the portal role can read.
-- This file is the one place allowed to join across modules (read model).
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE acl_grant (
  id             BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  resource_type  VARCHAR(64)   NOT NULL CHECK (resource_type IN ('matter', 'document', 'client', 'knowledge_item')),
  resource_id    BINARY(16)    NOT NULL,
  principal_type VARCHAR(64)   NOT NULL CHECK (principal_type IN ('user', 'role')),
  principal_id   BINARY(16)    NOT NULL,
  effect         VARCHAR(64)   NOT NULL DEFAULT 'allow' CHECK (effect IN ('allow', 'deny')),   -- deny wins (ethical wall)
  permission     VARCHAR(64)   NOT NULL DEFAULT 'read' CHECK (permission IN ('read', 'write')),
  reason         VARCHAR(1000) NOT NULL,
  valid_from     DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  valid_to       DATETIME(6),                                -- time-bound access (R11, R12)
  granted_by     BINARY(16)    NOT NULL,
  granted_at     DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  approval_id    BINARY(16),                                 -- → wf_approval_request for "Request access"
  revoked_at     DATETIME(6),
  revoked_by     BINARY(16),
  revoke_reason  VARCHAR(1000),
  CHECK (valid_to IS NULL OR valid_to > valid_from),
  CHECK (revoked_at IS NULL OR revoke_reason IS NOT NULL)
);
CREATE INDEX ix_acl_grant_resource  ON acl_grant (resource_type, resource_id, revoked_at);
CREATE INDEX ix_acl_grant_principal ON acl_grant (principal_type, principal_id, revoked_at);
CREATE TRIGGER acl_grant_no_delete BEFORE DELETE ON acl_grant FOR EACH ROW CALL sys_forbid_delete('acl_grant');

-- ---------------------------------------------------------------------------
-- Live roles of each user: assignment not revoked, role not archived.
CREATE VIEW acl_v_user_live_role AS
  SELECT ur.user_id, ur.role_id, ur.scope_type, ur.scope_id
  FROM iam_user_role ur
  JOIN iam_role r ON r.id = ur.role_id AND r.archived_at IS NULL
  WHERE ur.revoked_at IS NULL;

-- Live matter.read grants: the permission scope of the role together with the
-- scope of the assignment (a role given for one matter / client / practice area
-- reaches only that part of the firm).
CREATE VIEW acl_v_matter_read_grant AS
  SELECT lr.user_id, rp.scope AS perm_scope, lr.scope_type, lr.scope_id
  FROM acl_v_user_live_role lr
  JOIN iam_role_permission rp ON rp.role_id = lr.role_id
  WHERE rp.permission_code = 'matter.read' AND rp.scope <> 'none'
    AND NOT EXISTS (SELECT 1 FROM iam_user_permission up                 -- a person-level revoke wins
                    WHERE up.user_id = lr.user_id AND up.permission_code = 'matter.read'
                      AND up.effect = 'revoke' AND up.revoked_at IS NULL)
  UNION ALL
  SELECT up.user_id, up.scope, 'firm', NULL                                -- a person-level grant (iam_user_permission)
  FROM iam_user_permission up
  WHERE up.permission_code = 'matter.read' AND up.effect = 'grant'
    AND up.revoked_at IS NULL AND up.scope <> 'none';

-- ---------------------------------------------------------------------------
-- Matters a staff / external / auditor user may open.
--   any deny grant    → hidden, whatever else applies (ethical wall)
--   otherwise a live matter.read grant whose ASSIGNMENT scope covers the matter
--   (firm; or the same matter / client / practice area), and whose PERMISSION
--   scope reaches it:
--     own, assigned  → the user is on the current team (restricted matters too)
--     firm           → any standard matter
--     client_owned   → standard matter of a client the user is relationship partner of
--     practice_area  → standard matter in the assignment's practice area, or in a
--                      practice area of the user's capacity profile
--   or an explicit allow grant (needs some live matter.read grant).
-- The view is mergeable: callers filter it, e.g.
--   SELECT matter_id FROM acl_v_visible_matter WHERE user_id = ?
--   ... JOIN acl_v_visible_matter v ON v.matter_id = m.id AND v.user_id = ?
-- ---------------------------------------------------------------------------
CREATE VIEW acl_v_visible_matter AS
  SELECT u.id AS user_id, m.id AS matter_id
  FROM iam_user u
  JOIN mat_matter m
  WHERE u.status = 'active'
    AND (u.access_expires_at IS NULL OR u.access_expires_at > NOW(6))
    AND NOT EXISTS (SELECT 1 FROM acl_grant g
                    WHERE g.resource_type = 'matter' AND g.resource_id = m.id AND g.effect = 'deny'
                      AND g.revoked_at IS NULL AND g.valid_from <= NOW(6)
                      AND (g.valid_to IS NULL OR g.valid_to > NOW(6))
                      AND ((g.principal_type = 'user' AND g.principal_id = u.id)
                        OR (g.principal_type = 'role' AND g.principal_id IN (
                              SELECT lr.role_id FROM acl_v_user_live_role lr WHERE lr.user_id = u.id))))
    AND (
          EXISTS (SELECT 1 FROM acl_v_matter_read_grant g
                  WHERE g.user_id = u.id
                    AND (g.scope_type = 'firm'
                      OR (g.scope_type = 'matter'        AND g.scope_id = m.id)
                      OR (g.scope_type = 'client'        AND g.scope_id = m.client_id)
                      OR (g.scope_type = 'practice_area' AND g.scope_id = m.practice_area_id))
                    AND (
                          EXISTS (SELECT 1 FROM mat_team_member t
                                  WHERE t.matter_id = m.id AND t.user_id = u.id AND t.ended_at IS NULL)
                       OR (m.confidentiality = 'standard' AND (
                              g.perm_scope = 'firm'
                           OR (g.perm_scope = 'client_owned' AND EXISTS (
                                 SELECT 1 FROM crm_client c WHERE c.id = m.client_id AND c.relationship_partner_id = u.id))
                           OR (g.perm_scope = 'practice_area' AND (
                                 g.scope_type = 'practice_area'
                              OR EXISTS (SELECT 1 FROM cap_profile_practice_area pa
                                         WHERE pa.user_id = u.id AND pa.practice_area_id = m.practice_area_id)))))))
       OR (EXISTS (SELECT 1 FROM acl_v_matter_read_grant g WHERE g.user_id = u.id)
           AND EXISTS (SELECT 1 FROM acl_grant g
                       WHERE g.resource_type = 'matter' AND g.resource_id = m.id AND g.effect = 'allow'
                         AND g.revoked_at IS NULL AND g.valid_from <= NOW(6)
                         AND (g.valid_to IS NULL OR g.valid_to > NOW(6))
                         AND ((g.principal_type = 'user' AND g.principal_id = u.id)
                           OR (g.principal_type = 'role' AND g.principal_id IN (
                                 SELECT lr.role_id FROM acl_v_user_live_role lr WHERE lr.user_id = u.id)))))
    );

DELIMITER $$

CREATE FUNCTION acl_can_see_matter(p_user BINARY(16), p_matter BINARY(16)) RETURNS BOOLEAN
  READS SQL DATA SQL SECURITY DEFINER
BEGIN
  RETURN EXISTS (SELECT 1 FROM acl_v_visible_matter WHERE user_id = p_user AND matter_id = p_matter);
END$$

-- ---------------------------------------------------------------------------
-- Client portal read model. The portal role reads only these views (DEFINER
-- views, so it needs no table privileges). Per request the portal API sets:
--   SET @app_user_id    = UUID_TO_BIN('<portal user uuid>');
--   SET @app_client_id  = UUID_TO_BIN('<active organisation uuid>');
--   SET @app_session_id = UUID_TO_BIN('<iam_session uuid>');
--   SET @app_session_token_hash = '<SHA-256 hex of the session cookie>';
-- The token hash proves the request carries the user's cookie: ids alone are
-- not secret, so a portal API bug cannot act as another signed-in user.
-- Every view and every portal procedure (15_portal_api.sql) starts from
-- ptl_i_session_membership(): no live client-portal session + active
-- membership = no rows. (A MySQL view cannot read @variables itself; these
-- functions can.) ptl_i_* routines are internal: the portal role never gets
-- EXECUTE on them.
-- ---------------------------------------------------------------------------

-- Signed-in portal user with a live session, or NULL.
CREATE FUNCTION ptl_i_session_user() RETURNS BINARY(16)
  READS SQL DATA SQL SECURITY DEFINER
BEGIN
  RETURN (SELECT u.id
          FROM iam_user u
          JOIN iam_session s ON s.user_id = u.id
          WHERE u.id = @app_user_id
            AND s.id = @app_session_id
            AND s.token_hash = @app_session_token_hash
            AND u.status = 'active' AND u.user_type = 'client'
            AND s.portal = 'client_portal' AND s.revoked_at IS NULL
            AND s.idle_expires_at > NOW(6) AND s.absolute_expires_at > NOW(6));
END$$

-- Active membership of that user in the active organisation, or NULL.
CREATE FUNCTION ptl_i_session_membership() RETURNS BINARY(16)
  READS SQL DATA SQL SECURITY DEFINER
BEGIN
  RETURN (SELECT m.id
          FROM ptl_membership m
          WHERE m.user_id = ptl_i_session_user()
            AND m.client_id = @app_client_id
            AND m.status = 'active');
END$$

DELIMITER ;

CREATE VIEW ptl_v_my_matters AS
  SELECT m.id, m.matter_no, COALESCE(m.client_title, m.title) AS title, m.client_id,
         m.stage, m.sub_status, m.opened_at, m.completed_at, m.next_date
  FROM ptl_membership pm
  JOIN mat_matter m ON m.client_id = pm.client_id
  WHERE pm.id = ptl_i_session_membership()
    AND m.archived_at IS NULL
    AND m.stage IN ('preparation', 'active', 'completed', 'closed')
    AND (
          (pm.matter_scope = 'all' AND m.confidentiality = 'standard')
       OR EXISTS (SELECT 1 FROM ptl_matter_access a
                  WHERE a.membership_id = pm.id AND a.matter_id = m.id AND a.revoked_at IS NULL)
    );

CREATE VIEW ptl_v_documents AS
  SELECT d.id, d.title, d.document_type, d.matter_id, d.status, d.created_at,
         v.original_filename, v.mime_type, v.size_bytes, v.version_no,
         (d.source = 'client_portal') AS uploaded_by_client
  FROM doc_document d
  JOIN doc_version v ON v.id = d.current_version_id
  WHERE d.matter_id IN (SELECT id FROM ptl_v_my_matters)
    AND d.archived_at IS NULL
    AND (
          (d.visibility = 'client_visible' AND d.status = 'verified' AND v.scan_status = 'clean')
       OR (d.source = 'client_portal' AND v.uploaded_by = ptl_i_session_user())
    );

CREATE VIEW ptl_v_updates AS
  SELECT u.id, u.matter_id, u.subject, u.approved_body AS body, u.sent_at, u.approved_by
  FROM ptl_client_update u
  WHERE u.status = 'approved_sent'
    AND u.matter_id IN (SELECT id FROM ptl_v_my_matters);

CREATE VIEW ptl_v_actions AS
  SELECT a.id, a.action_no, a.matter_id, a.action_type, a.title, a.message, a.questions,
         a.subject_ref, a.due_at, a.sent_at, a.completed_at, a.cancelled_reason,
         CASE
           WHEN a.status IN ('sent', 'viewed') AND a.due_at < NOW(6) THEN 'overdue'
           WHEN a.status IN ('sent', 'viewed') THEN 'to_do'
           WHEN a.status IN ('responded', 'under_review') THEN 'under_review'
           ELSE a.status
         END AS client_state
  FROM ptl_membership pm
  JOIN ptl_client_action a ON a.client_id = pm.client_id
  JOIN ptl_action_recipient r ON r.action_id = a.id AND r.user_id = pm.user_id
  WHERE pm.id = ptl_i_session_membership()
    AND a.status <> 'draft'
    AND (a.matter_id IS NULL OR a.matter_id IN (SELECT id FROM ptl_v_my_matters));

-- Type, date, time and place only: the event title is internal text.
CREATE VIEW ptl_v_events AS
  SELECT e.id, e.matter_id, e.event_type, COALESCE(c.label, e.event_type) AS event_label,
         e.starts_at, e.ends_at, e.all_day, e.start_date, e.end_date, e.location, e.status
  FROM cal_event e
  LEFT JOIN cfg_code c ON c.list_code = 'event_type' AND c.code = e.event_type
  WHERE e.visibility = 'client_visible'
    AND e.status <> 'cancelled'
    AND e.matter_id IN (SELECT id FROM ptl_v_my_matters);

-- Communication log (SRS "Communication"): one read model over the three
-- sources instead of a fourth copy of the data.
CREATE VIEW comm_v_log AS
  SELECT 'interaction' AS comm_kind, i.id, i.client_id, i.matter_id, i.interaction_type AS channel,
         i.direction, i.summary AS body, i.visibility, i.occurred_at AS at, i.created_by AS actor_id
  FROM crm_interaction i WHERE i.archived_at IS NULL
  UNION ALL
  SELECT 'client_update', u.id, u.client_id, u.matter_id, CAST(u.channels AS CHAR),
         'outbound', u.approved_body, 'client_visible', u.sent_at, u.approved_by
  FROM ptl_client_update u WHERE u.status = 'approved_sent'
  UNION ALL
  SELECT 'portal_message', msg.id, t.client_id, t.matter_id, 'portal',
         CASE msg.sender_side WHEN 'client' THEN 'inbound' ELSE 'outbound' END,
         msg.body, 'client_visible', msg.sent_at, msg.sender_id
  FROM msg_message msg JOIN msg_thread t ON t.id = msg.thread_id
  WHERE msg.withdrawn_at IS NULL;
