-- =============================================================================
-- FIRM SCHEMA · 13 · Access control: ethical walls, explicit grants, portal views
-- Deny by default (SRS 3.2). The API enforces permissions (SEC-AUTH-009); the
-- database adds a second line of defence:
--   * acl_grant: explicit access lists for restricted matters / documents,
--     time-bound external specialists and auditors, and explicit denials.
--   * acl_visible_matter_ids(): one reference implementation of matter scope
--     reused by search, reports and exports (FR-094, FR-047).
--   * ptl_v_* views: the ONLY objects the portal database role can read.
-- This file is the one place allowed to join across modules (read model).
-- =============================================================================

-- SECURITY DEFINER functions below capture this search_path (SET search_path
-- FROM CURRENT). pg_temp goes last so a temporary table can never shadow a firm table.
SELECT set_config('search_path', current_schema() || ', public, pg_temp', false);

CREATE TABLE acl_grant (
  id             uuid        PRIMARY KEY DEFAULT uuidv7(),
  resource_type  text        NOT NULL CHECK (resource_type IN ('matter', 'document', 'client', 'knowledge_item')),
  resource_id    uuid        NOT NULL,
  principal_type text        NOT NULL CHECK (principal_type IN ('user', 'role')),
  principal_id   uuid        NOT NULL,
  effect         text        NOT NULL DEFAULT 'allow' CHECK (effect IN ('allow', 'deny')),   -- deny wins (ethical wall)
  permission     text        NOT NULL DEFAULT 'read' CHECK (permission IN ('read', 'write')),
  reason         text        NOT NULL,
  valid_from     timestamptz NOT NULL DEFAULT now(),
  valid_to       timestamptz,                                -- time-bound access (R11, R12)
  granted_by     uuid        NOT NULL,
  granted_at     timestamptz NOT NULL DEFAULT now(),
  approval_id    uuid,                                       -- → wf_approval_request for "Request access"
  revoked_at     timestamptz,
  revoked_by     uuid,
  revoke_reason  text,
  CHECK (valid_to IS NULL OR valid_to > valid_from),
  CHECK (revoked_at IS NULL OR revoke_reason IS NOT NULL)
);
CREATE INDEX ix_acl_grant_resource  ON acl_grant (resource_type, resource_id) WHERE revoked_at IS NULL;
CREATE INDEX ix_acl_grant_principal ON acl_grant (principal_type, principal_id) WHERE revoked_at IS NULL;

-- ---------------------------------------------------------------------------
-- Matters a staff / external / auditor user may open.
--   restricted matter → only current team or an allow grant
--   standard matter   → role scope 'firm', or team, or allow grant, or
--                       'client_owned' scope and the user is the relationship partner
--   any deny grant    → hidden, whatever else applies
-- ---------------------------------------------------------------------------
CREATE FUNCTION acl_visible_matter_ids(p_user uuid)
RETURNS TABLE (matter_id uuid)
LANGUAGE sql STABLE
SET search_path FROM CURRENT AS $$
  WITH scope AS (
    SELECT coalesce(max(CASE rp.scope WHEN 'firm' THEN 3 WHEN 'client_owned' THEN 2
                                      WHEN 'assigned' THEN 1 ELSE 0 END), 0) AS lvl
    FROM iam_user_role ur
    JOIN iam_role_permission rp ON rp.role_id = ur.role_id
    JOIN iam_user u ON u.id = ur.user_id
    WHERE ur.user_id = p_user
      AND ur.revoked_at IS NULL
      AND rp.permission_code = 'matter.read'
      AND u.status = 'active'
      AND (u.access_expires_at IS NULL OR u.access_expires_at > now())
  ),
  team AS (
    SELECT t.matter_id FROM mat_team_member t WHERE t.user_id = p_user AND t.ended_at IS NULL
  ),
  live_grant AS (
    SELECT g.resource_id AS matter_id, g.effect
    FROM acl_grant g
    WHERE g.resource_type = 'matter'
      AND g.revoked_at IS NULL
      AND g.valid_from <= now() AND (g.valid_to IS NULL OR g.valid_to > now())
      AND ((g.principal_type = 'user' AND g.principal_id = p_user)
        OR (g.principal_type = 'role' AND g.principal_id IN (
              SELECT ur.role_id FROM iam_user_role ur WHERE ur.user_id = p_user AND ur.revoked_at IS NULL)))
  )
  SELECT m.id
  FROM mat_matter m
  CROSS JOIN scope s
  WHERE s.lvl > 0
    AND NOT EXISTS (SELECT 1 FROM live_grant d WHERE d.matter_id = m.id AND d.effect = 'deny')
    AND (
          m.id IN (SELECT matter_id FROM team)
       OR m.id IN (SELECT matter_id FROM live_grant WHERE effect = 'allow')
       OR (m.confidentiality = 'standard' AND s.lvl = 3)
       OR (m.confidentiality = 'standard' AND s.lvl = 2 AND m.client_id IN (
             SELECT c.id FROM crm_client c WHERE c.relationship_partner_id = p_user))
    );
$$;

-- ---------------------------------------------------------------------------
-- Client portal read model. The portal role reads only these views. The API
-- sets the signed-in portal user per transaction:
--   SET LOCAL app.user_id    = '<portal user uuid>';
--   SET LOCAL app.client_id  = '<active organisation uuid>';
--   SET LOCAL app.session_id = '<iam_session uuid>';
-- Every view and every portal write function (15_portal_writes.sql) starts from
-- ptl_session_membership(): no live session + active membership = no rows.
-- Views are security barriers so filters cannot be bypassed by user predicates.
-- ---------------------------------------------------------------------------

-- Active membership of the signed-in portal user in the active organisation,
-- or NULL. SECURITY DEFINER because functions called from a view run with the
-- caller's privileges, and the portal role cannot read these tables directly.
CREATE FUNCTION ptl_session_membership() RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path FROM CURRENT AS $$
  SELECT m.id
  FROM ptl_membership m
  JOIN iam_user u    ON u.id = m.user_id
  JOIN iam_session s ON s.user_id = m.user_id
  WHERE m.user_id   = nullif(current_setting('app.user_id', true), '')::uuid
    AND m.client_id = nullif(current_setting('app.client_id', true), '')::uuid
    AND s.id        = nullif(current_setting('app.session_id', true), '')::uuid
    AND m.status = 'active'
    AND u.status = 'active' AND u.user_type = 'client'
    AND s.portal = 'client_portal' AND s.revoked_at IS NULL
    AND s.idle_expires_at > now() AND s.absolute_expires_at > now()
$$;

CREATE VIEW ptl_v_my_matters WITH (security_barrier = true) AS
  SELECT m.id, m.matter_no, coalesce(m.client_title, m.title) AS title, m.client_id,
         m.stage, m.sub_status, m.opened_at, m.completed_at, m.next_date
  FROM mat_matter m
  JOIN ptl_membership pm
    ON pm.client_id = m.client_id
   AND pm.id = ptl_session_membership()
  WHERE m.archived_at IS NULL
    AND m.stage IN ('preparation', 'active', 'completed', 'closed')
    AND (
          (pm.matter_scope = 'all' AND m.confidentiality = 'standard')
       OR EXISTS (SELECT 1 FROM ptl_matter_access a
                  WHERE a.membership_id = pm.id AND a.matter_id = m.id AND a.revoked_at IS NULL)
    );

CREATE VIEW ptl_v_documents WITH (security_barrier = true) AS
  SELECT d.id, d.title, d.document_type, d.matter_id, d.status, d.created_at,
         v.original_filename, v.mime_type, v.size_bytes, v.version_no,
         (d.source = 'client_portal') AS uploaded_by_client
  FROM doc_document d
  JOIN doc_version v ON v.id = d.current_version_id
  WHERE d.matter_id IN (SELECT id FROM ptl_v_my_matters)
    AND d.archived_at IS NULL
    AND (
          (d.visibility = 'client_visible' AND d.status = 'verified' AND v.scan_status = 'clean')
       OR (d.source = 'client_portal' AND v.uploaded_by = nullif(current_setting('app.user_id', true), '')::uuid)
    );

CREATE VIEW ptl_v_updates WITH (security_barrier = true) AS
  SELECT u.id, u.matter_id, u.subject, u.approved_body AS body, u.sent_at, u.approved_by
  FROM ptl_client_update u
  WHERE u.status = 'approved_sent'
    AND u.matter_id IN (SELECT id FROM ptl_v_my_matters);

CREATE VIEW ptl_v_actions WITH (security_barrier = true) AS
  SELECT a.id, a.action_no, a.matter_id, a.action_type, a.title, a.message, a.questions,
         a.subject_ref, a.due_at, a.sent_at, a.completed_at, a.cancelled_reason,
         CASE
           WHEN a.status IN ('sent', 'viewed') AND a.due_at < now() THEN 'overdue'
           WHEN a.status IN ('sent', 'viewed') THEN 'to_do'
           WHEN a.status IN ('responded', 'under_review') THEN 'under_review'
           ELSE a.status
         END AS client_state
  FROM ptl_client_action a
  WHERE a.status <> 'draft'
    AND ptl_session_membership() IS NOT NULL
    AND a.client_id = nullif(current_setting('app.client_id', true), '')::uuid
    AND (a.matter_id IS NULL OR a.matter_id IN (SELECT id FROM ptl_v_my_matters))
    AND EXISTS (SELECT 1 FROM ptl_action_recipient r
                WHERE r.action_id = a.id
                  AND r.user_id = nullif(current_setting('app.user_id', true), '')::uuid);

CREATE VIEW ptl_v_events WITH (security_barrier = true) AS
  SELECT e.id, e.matter_id, e.event_type, e.title, e.starts_at, e.ends_at, e.all_day, e.location, e.status
  FROM cal_event e
  WHERE e.client_visible
    AND e.status <> 'cancelled'
    AND e.matter_id IN (SELECT id FROM ptl_v_my_matters);

-- Communication log (SRS "Communication"): one read model over the three
-- sources instead of a fourth copy of the data.
CREATE VIEW comm_v_log AS
  SELECT 'interaction'::text AS comm_kind, i.id, i.client_id, i.matter_id, i.interaction_type AS channel,
         i.direction, i.summary AS body, i.visibility, i.occurred_at AS at, i.created_by AS actor_id
  FROM crm_interaction i WHERE i.archived_at IS NULL
  UNION ALL
  SELECT 'client_update', u.id, u.client_id, u.matter_id, array_to_string(u.channels, ','),
         'outbound', u.approved_body, 'client_visible', u.sent_at, u.approved_by
  FROM ptl_client_update u WHERE u.status = 'approved_sent'
  UNION ALL
  SELECT 'portal_message', msg.id, t.client_id, t.matter_id, 'portal',
         CASE msg.sender_side WHEN 'client' THEN 'inbound' ELSE 'outbound' END,
         msg.body, 'client_visible', msg.sent_at, msg.sender_id
  FROM msg_message msg JOIN msg_thread t ON t.id = msg.thread_id
  WHERE msg.withdrawn_at IS NULL;
