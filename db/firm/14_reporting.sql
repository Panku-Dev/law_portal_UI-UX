-- =============================================================================
-- FIRM DATABASE · 14 · Reporting read models (module M8)
-- Derived states live in views so they are never stale. Heavy reports run on a
-- read replica; materialise (summary tables filled by a job) only when a report
-- is measured to be slow. Reports must still be filtered by acl_v_visible_matter
-- for the person asking (FR-094).
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- Client action state per SRS §6.2 (Overdue is derived).
CREATE VIEW rpt_v_client_action_state AS
  SELECT a.*,
         CASE
           WHEN a.status IN ('sent', 'viewed') AND a.due_at IS NOT NULL AND a.due_at < UTC_TIMESTAMP(6) THEN 'overdue'
           ELSE a.status
         END AS effective_status
  FROM ptl_client_action a;

-- Obligation due band (DESIGN_GUIDE §5.1: > 30 days neutral, ≤ 30 warn, overdue bad).
-- Due dates are calendar dates in the firm's time zone, so compare with sys_firm_today().
CREATE VIEW rpt_v_obligation_state AS
  SELECT o.*,
         CASE
           WHEN o.status IN ('completed', 'cancelled') THEN o.status
           WHEN o.due_date < sys_firm_today() THEN 'overdue'
           WHEN o.due_date <= sys_firm_today() + INTERVAL 30 DAY THEN 'due_soon'
           ELSE 'upcoming'
         END AS due_band,
         DATEDIFF(o.due_date, sys_firm_today()) AS days_to_due
  FROM cmp_obligation o
  WHERE o.archived_at IS NULL;

-- Task state with derived Overdue.
CREATE VIEW rpt_v_task_state AS
  SELECT t.*,
         (t.status NOT IN ('completed', 'cancelled') AND t.due_at < NOW(6)) AS is_overdue
  FROM tsk_task t;

-- Matter portfolio (REP-02): status, practice, priority, owner, next date, readiness, ageing.
CREATE VIEW rpt_v_matter_portfolio AS
  SELECT m.id, m.matter_no, m.title, m.client_id, c.display_name AS client_name,
         m.practice_area_id, pa.name AS practice_area, m.matter_type_id, mt.name AS matter_type,
         m.stage, m.sub_status, m.priority, m.confidentiality,
         m.lead_user_id, u.full_name AS lead_name,
         m.next_date, m.readiness_score, m.opened_at,
         DATEDIFF(sys_firm_today(), m.opened_at) AS age_days,
         (m.lead_user_id IS NULL AND m.stage NOT IN ('closed', 'cancelled')) AS is_unassigned,
         (SELECT COUNT(*) FROM tsk_task t
           WHERE t.matter_id = m.id AND t.status NOT IN ('completed', 'cancelled') AND t.due_at < NOW(6)) AS overdue_tasks,
         (SELECT COUNT(*) FROM doc_requirement r
           WHERE r.matter_id = m.id AND r.status IN ('missing', 'requested', 'revision_required')) AS missing_documents
  FROM mat_matter m
  LEFT JOIN crm_client c         ON c.id = m.client_id
  LEFT JOIN cfg_practice_area pa ON pa.id = m.practice_area_id
  LEFT JOIN cfg_matter_type mt   ON mt.id = m.matter_type_id
  LEFT JOIN iam_user u           ON u.id = m.lead_user_id
  WHERE m.archived_at IS NULL;

-- Intake to matter time (REP-08).
CREATE VIEW rpt_v_intake_sla AS
  SELECT i.id, i.intake_no, i.status, i.received_at, i.converted_at, i.rejected_at,
         CASE WHEN i.converted_at IS NOT NULL
              THEN ROUND(TIMESTAMPDIFF(SECOND, i.received_at, i.converted_at) / 86400.0, 1) END AS days_to_matter,
         DATEDIFF(sys_firm_today(), i.received_at) AS open_age_days
  FROM int_request i
  WHERE i.archived_at IS NULL;

-- Orphan check for soft references (run nightly by the maintenance job).
-- Each row is a broken cross-module reference to investigate.
CREATE VIEW sys_orphan_check AS
  SELECT 'mat_matter.client_id' AS reference, m.id AS row_id, m.client_id AS missing_id
  FROM mat_matter m WHERE NOT EXISTS (SELECT 1 FROM crm_client c WHERE c.id = m.client_id)
  UNION ALL
  SELECT 'mat_matter.lead_user_id', m.id, m.lead_user_id
  FROM mat_matter m WHERE m.lead_user_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM iam_user u WHERE u.id = m.lead_user_id)
  UNION ALL
  SELECT 'mat_team_member.user_id', t.id, t.user_id
  FROM mat_team_member t WHERE NOT EXISTS (SELECT 1 FROM iam_user u WHERE u.id = t.user_id)
  UNION ALL
  SELECT 'tsk_task.matter_id', t.id, t.matter_id
  FROM tsk_task t WHERE t.matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = t.matter_id)
  UNION ALL
  SELECT 'doc_document.matter_id', d.id, d.matter_id
  FROM doc_document d WHERE d.matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = d.matter_id)
  UNION ALL
  SELECT 'cmp_obligation.client_id', o.id, o.client_id
  FROM cmp_obligation o WHERE NOT EXISTS (SELECT 1 FROM crm_client c WHERE c.id = o.client_id)
  UNION ALL
  SELECT 'ptl_membership.user_id', p.id, p.user_id
  FROM ptl_membership p WHERE NOT EXISTS (SELECT 1 FROM iam_user u WHERE u.id = p.user_id)
  UNION ALL
  SELECT 'ptl_membership.client_id', p.id, p.client_id
  FROM ptl_membership p WHERE NOT EXISTS (SELECT 1 FROM crm_client c WHERE c.id = p.client_id)
  UNION ALL
  SELECT 'ptl_matter_access.matter_id', a.id, a.matter_id
  FROM ptl_matter_access a WHERE NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = a.matter_id)
  UNION ALL
  SELECT 'ptl_client_action.matter_id', a.id, a.matter_id
  FROM ptl_client_action a WHERE a.matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = a.matter_id)
  UNION ALL
  SELECT 'ptl_client_update.matter_id', u.id, u.matter_id
  FROM ptl_client_update u WHERE NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = u.matter_id)
  UNION ALL
  SELECT 'msg_thread.client_id', t.id, t.client_id
  FROM msg_thread t WHERE NOT EXISTS (SELECT 1 FROM crm_client c WHERE c.id = t.client_id)
  UNION ALL
  SELECT 'int_request.matter_id', i.id, i.matter_id
  FROM int_request i WHERE i.matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = i.matter_id)
  UNION ALL
  SELECT 'cal_event.matter_id', e.id, e.matter_id
  FROM cal_event e WHERE e.matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = e.matter_id)
  UNION ALL
  SELECT 'doc_evidence.matter_id', v.id, v.matter_id
  FROM doc_evidence v WHERE NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = v.matter_id)
  UNION ALL
  SELECT 'ai_assessment.matter_id', a.id, a.matter_id
  FROM ai_assessment a WHERE NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = a.matter_id)
  UNION ALL
  SELECT 'note.matter_id', n.id, n.matter_id
  FROM note n WHERE n.matter_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = n.matter_id)
  UNION ALL
  SELECT 'note.client_id', n.id, n.client_id
  FROM note n WHERE n.client_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM crm_client c WHERE c.id = n.client_id)
  UNION ALL
  -- polymorphic owners of documents and tasks (context registry)
  SELECT CONCAT('doc_document.context:', d.context_type), d.id, d.context_id
  FROM doc_document d
  WHERE (d.context_type = 'matter' AND NOT EXISTS (SELECT 1 FROM mat_matter m WHERE m.id = d.context_id))
     OR (d.context_type = 'client' AND NOT EXISTS (SELECT 1 FROM crm_client c WHERE c.id = d.context_id))
     OR (d.context_type = 'intake' AND NOT EXISTS (SELECT 1 FROM int_request i WHERE i.id = d.context_id))
     OR (d.context_type = 'client_action' AND NOT EXISTS (SELECT 1 FROM ptl_client_action a WHERE a.id = d.context_id))
  UNION ALL
  SELECT CONCAT('tsk_task.context:', t.context_type), t.id, t.context_id
  FROM tsk_task t
  WHERE (t.context_type = 'client' AND NOT EXISTS (SELECT 1 FROM crm_client c WHERE c.id = t.context_id))
     OR (t.context_type = 'obligation' AND NOT EXISTS (SELECT 1 FROM cmp_obligation o WHERE o.id = t.context_id))
     OR (t.context_type = 'intake' AND NOT EXISTS (SELECT 1 FROM int_request i WHERE i.id = t.context_id))
  UNION ALL
  -- drift: the matter's lead must be its active Lead team member
  SELECT 'mat_matter.lead_user_id (not the active Lead)', m.id, m.lead_user_id
  FROM mat_matter m
  WHERE NOT (m.lead_user_id <=> (SELECT t.user_id FROM mat_team_member t
                                 WHERE t.matter_id = m.id AND t.role = 'lead' AND t.ended_at IS NULL));
