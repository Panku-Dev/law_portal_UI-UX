-- =============================================================================
-- FIRM SCHEMA · 14 · Reporting read models (module M8)
-- Derived states live in views so they are never stale. Heavy reports run on a
-- read replica; materialise only when a report is measured to be slow.
-- Reports must still be filtered by acl_visible_matter_ids() (FR-094).
-- =============================================================================

-- Client action state per SRS §6.2 (Overdue is derived).
CREATE VIEW rpt_v_client_action_state AS
  SELECT a.*,
         CASE
           WHEN a.status IN ('sent', 'viewed') AND a.due_at IS NOT NULL AND a.due_at < now() THEN 'overdue'
           ELSE a.status
         END AS effective_status
  FROM ptl_client_action a;

-- Obligation due band (DESIGN_GUIDE §5.1: > 30 days neutral, ≤ 30 warn, overdue bad).
CREATE VIEW rpt_v_obligation_state AS
  SELECT o.*,
         CASE
           WHEN o.status IN ('completed', 'cancelled') THEN o.status
           WHEN o.due_date < current_date THEN 'overdue'
           WHEN o.due_date <= current_date + 30 THEN 'due_soon'
           ELSE 'upcoming'
         END AS due_band,
         (o.due_date - current_date) AS days_to_due
  FROM cmp_obligation o
  WHERE o.archived_at IS NULL;

-- Task state with derived Overdue.
CREATE VIEW rpt_v_task_state AS
  SELECT t.*,
         (t.status NOT IN ('completed', 'cancelled') AND t.due_at < now()) AS is_overdue
  FROM tsk_task t;

-- Matter portfolio (REP-02): status, practice, priority, owner, next date, readiness, ageing.
CREATE VIEW rpt_v_matter_portfolio AS
  SELECT m.id, m.matter_no, m.title, m.client_id, c.display_name AS client_name,
         m.practice_area_id, pa.name AS practice_area, m.matter_type_id, mt.name AS matter_type,
         m.stage, m.sub_status, m.priority, m.confidentiality,
         m.lead_user_id, u.full_name AS lead_name,
         m.next_date, m.readiness_score, m.opened_at,
         (current_date - m.opened_at::date) AS age_days,
         (m.lead_user_id IS NULL AND m.stage NOT IN ('closed', 'cancelled')) AS is_unassigned,
         (SELECT count(*) FROM tsk_task t
           WHERE t.matter_id = m.id AND t.status NOT IN ('completed', 'cancelled') AND t.due_at < now()) AS overdue_tasks,
         (SELECT count(*) FROM doc_requirement r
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
              THEN round(extract(epoch FROM (i.converted_at - i.received_at)) / 86400.0, 1) END AS days_to_matter,
         (current_date - i.received_at::date) AS open_age_days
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
  FROM ptl_membership p WHERE NOT EXISTS (SELECT 1 FROM iam_user u WHERE u.id = p.user_id);
