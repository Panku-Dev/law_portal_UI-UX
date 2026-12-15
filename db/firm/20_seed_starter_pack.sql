-- =============================================================================
-- FIRM DATABASE · 20 · Starter pack (configuration only, never data)
-- Applied once when a firm is onboarded. Every value is SAMPLE configuration
-- the firm admin can change in Settings; nothing here is a locked requirement.
-- Idempotent: safe to re-run (ON DUPLICATE KEY UPDATE x = x leaves existing rows alone).
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- Roles (SRS §3, R1..R12) ------------------------------------------------------
INSERT INTO iam_role (code, name, audience, is_system, is_privileged) VALUES
  ('system_admin',         'System administrator',         'staff',    true, true),
  ('management',           'Managing partner / management','staff',    true, true),
  ('relationship_partner', 'Relationship partner',         'staff',    true, false),
  ('lead_counsel',         'Lead counsel / senior lawyer', 'staff',    true, false),
  ('associate',            'Associate / researcher',       'staff',    true, false),
  ('legal_ops',            'Legal operations',             'staff',    true, false),
  ('compliance_officer',   'Compliance / client service',  'staff',    true, false),
  ('finance_viewer',       'Finance / billing viewer',     'staff',    true, false),
  ('client_admin',         'Client organisation admin',    'client',   true, false),
  ('client_user',          'Client authorised user',       'client',   true, false),
  ('external_specialist',  'External specialist',          'external', true, false),
  ('auditor',              'Auditor / read-only reviewer', 'auditor',  true, false)
ON DUPLICATE KEY UPDATE code = code;

-- Practice areas offered in New intake (Settings → Matter setup). Sample configuration; a firm renames, adds or archives its own.
INSERT INTO cfg_practice_area (code, name, sort) VALUES
  ('corporate',    'Corporate and commercial',  1),
  ('litigation',   'Litigation and disputes',   2),
  ('banking',      'Banking and finance',       3),
  ('employment',   'Employment and labour',     4),
  ('real_estate',  'Real estate and property',  5),
  ('family',       'Family law',                6),
  ('ip',           'Intellectual property',     7),
  ('tax',          'Tax',                       8),
  ('regulatory',   'Regulatory and compliance', 9)
ON DUPLICATE KEY UPDATE code = code;

-- Matter types offered in New intake (Settings → Matter setup). Sample configuration; a firm adds or archives its own.
INSERT INTO cfg_matter_type (code, name) VALUES
  ('litigation',    'Litigation'),
  ('advisory',      'Advisory'),
  ('transaction',   'Transaction'),
  ('recovery_suit', 'Recovery suit'),
  ('compliance',    'Compliance'),
  ('licensing',     'Licensing')
ON DUPLICATE KEY UPDATE code = code;

-- Permission catalogue (SRS §3.2 baseline matrix: area × level). A firm may add rows; the API reads it
-- to build the "Permissions" checkboxes. is_privileged = giving it to a person needs a second administrator.
INSERT INTO iam_permission (code, label, area, description, default_scope, is_privileged, sort) VALUES
  ('client.read',           'View clients',                   'crm',        'Open client records and contacts',                         'assigned',     false, 10),
  ('client.write',          'Edit clients',                   'crm',        'Create and change clients, contacts and interactions',     'assigned',     false, 11),
  ('intake.manage',         'Manage intake',                  'crm',        'Review and set up new requests',                           'firm',         false, 12),
  ('matter.read',           'View matters',                   'matter',     'Open matters the person is allowed to see',                'assigned',     false, 20),
  ('matter.write',          'Edit matters',                   'matter',     'Update matters, tasks, documents and notes',               'assigned',     false, 21),
  ('matter.close',          'Close and reopen matters',       'matter',     'Archive or reopen a matter',                               'assigned',     false, 22),
  ('ai.generate',           'Draft with AI',                  'ai',         'Ask for AI-assisted drafts and research',                  'assigned',     false, 30),
  ('ai.approve',            'Approve AI output',              'ai',         'Approve AI drafts and legal outputs',                      'assigned',     false, 31),
  ('client_update.approve',  'Approve client updates',        'ai',         'Approve updates before the client sees them',              'assigned',     false, 32),
  ('knowledge.read',        'Search Archive',                 'knowledge',  'Search and reuse approved items in the Archive',           'firm',         false, 40),
  ('knowledge.review',      'Review Archive',                 'knowledge',  'Approve items submitted to the Archive',                   'firm',         false, 41),
  ('capacity.read',         'View team capacity',             'capacity',   'See workload and availability',                            'own',          false, 50),
  ('team.assign',           'Assign teams',                   'capacity',   'Assign people to matters',                                 'firm',         false, 51),
  ('obligation.read',       'View compliance',                'compliance', 'See obligations, renewals and alerts',                     'assigned',     false, 60),
  ('obligation.manage',     'Manage compliance',              'compliance', 'Create and update obligations and reminders',              'firm',         false, 61),
  ('report.read',           'View reports',                   'reports',    'Open dashboards and reports',                              'own',          false, 70),
  ('audit.read',            'View audit log',                 'admin',      'Read the firm audit log',                                  'firm',         true,  80),
  ('config.manage',         'Manage firm settings',           'admin',      'Change firm configuration and security settings',          'firm',         true,  81),
  ('user.manage',           'Manage users and roles',         'admin',      'Invite users and change roles and permissions',            'firm',         true,  82)
ON DUPLICATE KEY UPDATE code = code;

-- Role defaults (SRS §3.2, BRD §7.2). One row = one permission and how far it reaches for that role.
-- A person's own grants and revokes (iam_user_permission) are applied on top.
INSERT INTO iam_role_permission (role_id, permission_code, scope)
SELECT r.id, p.permission_code, p.scope
FROM (VALUES
  ROW('management',           'client.read',          'firm'),
  ROW('management',           'client.write',         'firm'),
  ROW('management',           'matter.read',          'firm'),
  ROW('management',           'matter.write',         'firm'),
  ROW('management',           'ai.approve',           'firm'),
  ROW('management',           'knowledge.read',       'firm'),
  ROW('management',           'capacity.read',        'firm'),
  ROW('management',           'team.assign',          'firm'),
  ROW('management',           'obligation.read',      'firm'),
  ROW('management',           'obligation.manage',    'firm'),
  ROW('management',           'report.read',          'firm'),
  ROW('relationship_partner', 'client.read',          'client_owned'),
  ROW('relationship_partner', 'client.write',         'client_owned'),
  ROW('relationship_partner', 'matter.read',          'client_owned'),
  ROW('relationship_partner', 'matter.write',         'client_owned'),
  ROW('relationship_partner', 'ai.approve',           'client_owned'),
  ROW('relationship_partner', 'client_update.approve','client_owned'),
  ROW('relationship_partner', 'knowledge.read',       'firm'),
  ROW('relationship_partner', 'capacity.read',        'firm'),
  ROW('relationship_partner', 'obligation.read',      'client_owned'),
  ROW('relationship_partner', 'obligation.manage',    'client_owned'),
  ROW('relationship_partner', 'report.read',          'client_owned'),
  ROW('lead_counsel',         'client.read',          'assigned'),
  ROW('lead_counsel',         'matter.read',          'assigned'),
  ROW('lead_counsel',         'matter.write',         'assigned'),
  ROW('lead_counsel',         'matter.close',         'assigned'),
  ROW('lead_counsel',         'ai.generate',          'assigned'),
  ROW('lead_counsel',         'ai.approve',           'assigned'),
  ROW('lead_counsel',         'client_update.approve','assigned'),
  ROW('lead_counsel',         'knowledge.read',       'firm'),
  ROW('lead_counsel',         'capacity.read',        'assigned'),
  ROW('lead_counsel',         'obligation.read',      'assigned'),
  ROW('lead_counsel',         'report.read',          'assigned'),
  ROW('associate',            'client.read',          'assigned'),
  ROW('associate',            'matter.read',          'assigned'),
  ROW('associate',            'matter.write',         'assigned'),
  ROW('associate',            'ai.generate',          'assigned'),
  ROW('associate',            'knowledge.read',       'firm'),
  ROW('associate',            'capacity.read',        'own'),
  ROW('associate',            'obligation.read',      'assigned'),
  ROW('associate',            'report.read',          'own'),
  ROW('legal_ops',            'client.read',          'firm'),
  ROW('legal_ops',            'client.write',         'firm'),
  ROW('legal_ops',            'intake.manage',        'firm'),
  ROW('legal_ops',            'matter.read',          'firm'),
  ROW('legal_ops',            'matter.write',         'firm'),
  ROW('legal_ops',            'ai.generate',          'firm'),
  ROW('legal_ops',            'knowledge.read',       'firm'),
  ROW('legal_ops',            'capacity.read',        'firm'),
  ROW('legal_ops',            'obligation.read',      'firm'),
  ROW('legal_ops',            'obligation.manage',    'firm'),
  ROW('legal_ops',            'report.read',          'firm'),
  ROW('compliance_officer',   'client.read',          'firm'),
  ROW('compliance_officer',   'client.write',         'firm'),
  ROW('compliance_officer',   'matter.read',          'assigned'),
  ROW('compliance_officer',   'ai.generate',          'assigned'),
  ROW('compliance_officer',   'knowledge.read',       'firm'),
  ROW('compliance_officer',   'capacity.read',        'firm'),
  ROW('compliance_officer',   'obligation.read',      'firm'),
  ROW('compliance_officer',   'obligation.manage',    'firm'),
  ROW('compliance_officer',   'report.read',          'firm'),
  ROW('finance_viewer',       'matter.read',          'none'),
  ROW('finance_viewer',       'client.read',          'assigned'),
  ROW('finance_viewer',       'report.read',          'firm'),
  ROW('system_admin',         'matter.read',          'none'),
  ROW('system_admin',         'config.manage',        'firm'),
  ROW('system_admin',         'user.manage',          'firm'),
  ROW('system_admin',         'audit.read',           'firm'),
  ROW('external_specialist',  'matter.read',          'assigned'),
  ROW('auditor',              'matter.read',          'assigned'),
  ROW('auditor',              'audit.read',           'assigned')
) AS p (role_code, permission_code, scope)
JOIN iam_role r ON r.code = p.role_code
ON DUPLICATE KEY UPDATE role_id = role_id;

-- Code lists (sample vocabulary) -----------------------------------------------
INSERT INTO cfg_code (list_code, code, label, semantic, tone, sort, attrs, is_system) VALUES
  ('priority', 'high',   'High',   'high',   'bad',     1, '{}', true),
  ('priority', 'medium', 'Medium', 'medium', 'warn',    2, '{}', true),
  ('priority', 'low',    'Low',    'low',    'neutral', 3, '{}', true),

  ('matter_outcome', 'won',              'Won',              NULL, 'ok',      1, '{}', false),
  ('matter_outcome', 'settled',          'Settled',          NULL, 'info',    2, '{}', false),
  ('matter_outcome', 'lost',             'Lost',             NULL, 'bad',     3, '{}', false),
  ('matter_outcome', 'withdrawn',        'Withdrawn',        NULL, 'neutral', 4, '{}', false),
  ('matter_outcome', 'advice_delivered', 'Advice delivered', NULL, 'ok',      5, '{}', false),

  ('closure_reason', 'concluded',          'Matter concluded',   NULL, NULL, 1, '{}', false),
  ('closure_reason', 'client_instruction', 'Client instruction', NULL, NULL, 2, '{}', false),
  ('closure_reason', 'transferred_out',    'Transferred out',    NULL, NULL, 3, '{}', false),
  ('closure_reason', 'duplicate',          'Duplicate',          NULL, NULL, 4, '{}', false),

  ('source_type', 'whatsapp', 'WhatsApp',          NULL, NULL, 1, '{}', true),
  ('source_type', 'email',    'Email',             NULL, NULL, 2, '{}', true),
  ('source_type', 'phone',    'Phone call',        NULL, NULL, 3, '{}', true),
  ('source_type', 'meeting',  'Meeting',           NULL, NULL, 4, '{}', true),
  ('source_type', 'letter',   'Letter or courier', NULL, NULL, 5, '{}', true),
  ('source_type', 'walk_in',  'Walk-in',           NULL, NULL, 6, '{}', true),
  ('source_type', 'other',    'Other',             NULL, NULL, 7, '{}', true),

  ('document_type', 'pleading',     'Pleading',           NULL, NULL, 1, '{"default_visibility":"internal"}', false),
  ('document_type', 'court_order',  'Court order',        NULL, NULL, 2, '{"default_visibility":"client_visible"}', false),
  ('document_type', 'client_kyc',   'Client KYC',         NULL, NULL, 3, '{"default_visibility":"restricted"}', false),
  ('document_type', 'evidence',     'Evidence',           NULL, NULL, 4, '{"default_visibility":"internal"}', false),
  ('document_type', 'correspondence','Correspondence',    NULL, NULL, 5, '{"default_visibility":"internal"}', false),
  ('document_type', 'ai_draft',     'AI-assisted draft',  NULL, NULL, 9, '{"default_visibility":"internal","fixed":true}', true),

  ('event_type', 'hearing',    'Hearing',         'hearing',    'accent', 1, '{}', true),
  ('event_type', 'deadline',   'Deadline',        'deadline',   'warn',   2, '{}', true),
  ('event_type', 'meeting',    'Meeting',         'meeting',    'info',   3, '{}', true),
  ('event_type', 'compliance', 'Compliance date', 'compliance', 'warn',   4, '{}', true),
  ('event_type', 'internal',   'Internal',        'internal',   'neutral',5, '{}', true),

  ('interaction_type', 'meeting',      'Meeting',            NULL, NULL, 1, '{}', true),
  ('interaction_type', 'call',         'Call',               NULL, NULL, 2, '{}', true),
  ('interaction_type', 'pasted_email', 'Email (pasted)',     NULL, NULL, 3, '{}', true),
  ('interaction_type', 'portal',       'Portal interaction', NULL, NULL, 4, '{}', true),

  ('party_role', 'client',          'Client',          NULL, NULL, 1, '{}', true),
  ('party_role', 'opposing_party',  'Opposing party',  NULL, NULL, 2, '{}', true),
  ('party_role', 'opposing_counsel','Opposing counsel',NULL, NULL, 3, '{}', false),
  ('party_role', 'other',           'Other party',     NULL, NULL, 4, '{}', true),

  ('relationship_type', 'parent',     'Parent',               NULL, NULL, 1, '{}', true),
  ('relationship_type', 'subsidiary', 'Subsidiary',           NULL, NULL, 2, '{}', true),
  ('relationship_type', 'sister',     'Sister concern / group', NULL, NULL, 3, '{}', true),
  ('relationship_type', 'other',      'Other',                NULL, NULL, 4, '{}', true),

  ('seniority', 'partner',   'Partner',          NULL, NULL, 1, '{}', false),
  ('seniority', 'senior',    'Senior associate', NULL, NULL, 2, '{}', false),
  ('seniority', 'associate', 'Associate',        NULL, NULL, 3, '{}', false),
  ('seniority', 'junior',    'Junior associate', NULL, NULL, 4, '{}', false),

  ('research_source', 'firm_archive',     'Firm archive',     NULL, 'accent',  0, '{}', true),
  ('research_source', 'manupatra',        'Manupatra',        NULL, 'neutral', 1, '{"licence_required":true}', false),
  ('research_source', 'bd_law_services',  'BD Law Services',  NULL, 'neutral', 2, '{"licence_required":true}', false),
  ('research_source', 'digital_bld',      'Digital BLD',      NULL, 'neutral', 3, '{"licence_required":true}', false),
  ('research_source', 'bd_lpr',           'BD LPR',           NULL, 'neutral', 4, '{"licence_required":true}', false),
  ('research_source', 'ain_bd',           'AIN BD',           NULL, 'neutral', 5, '{"licence_required":true}', false)
ON DUPLICATE KEY UPDATE list_code = list_code;

-- Matter workflow (SRS §6.1 on the stage + sub-status model, DESIGN_GUIDE §5.2) --
INSERT INTO cfg_status_transition (workflow_code, from_status, to_status, reason_required, permission_code)
SELECT 'matter', f, t, true, p
FROM (VALUES
  ROW('intake',            'assessment',        NULL),
  ROW('intake',            'cancelled',         NULL),
  ROW('assessment',        'preparation',       NULL),
  ROW('assessment',        'on_hold',           NULL),
  ROW('assessment',        'cancelled',         NULL),
  ROW('preparation',       'active',            NULL),
  ROW('preparation',       'awaiting_client',   NULL),
  ROW('preparation',       'hearing_scheduled', NULL),
  ROW('preparation',       'on_hold',           NULL),
  ROW('active',            'awaiting_client',   NULL),
  ROW('active',            'hearing_scheduled', NULL),
  ROW('active',            'on_hold',           NULL),
  ROW('active',            'completed',         'matter.close'),
  ROW('awaiting_client',   'preparation',       NULL),
  ROW('awaiting_client',   'active',            NULL),
  ROW('awaiting_client',   'completed',         'matter.close'),
  ROW('awaiting_client',   'on_hold',           NULL),
  ROW('hearing_scheduled', 'active',            NULL),
  ROW('hearing_scheduled', 'awaiting_client',   NULL),
  ROW('hearing_scheduled', 'completed',         'matter.close'),
  ROW('on_hold',           'assessment',        NULL),
  ROW('on_hold',           'preparation',       NULL),
  ROW('on_hold',           'active',            NULL),
  ROW('on_hold',           'completed',         'matter.close'),
  ROW('on_hold',           'cancelled',         NULL),
  ROW('completed',         'closed',            'matter.close'),
  ROW('completed',         'active',            'matter.reopen'),
  ROW('closed',            'active',            'matter.reopen'),
  ROW('cancelled',         'assessment',        'matter.reopen')
) AS x (f, t, p)
ON DUPLICATE KEY UPDATE workflow_code = workflow_code;

-- Settings (sample defaults; every one is editable in Settings) ----------------
INSERT INTO cfg_setting (namespace, setting_key, value, description) VALUES
  ('security', 'mfa_required_staff',       'true',  'MFA for all staff unless SSO'),
  ('security', 'mfa_required_client_admin','true',  'Two-step sign-in for client administrators'),
  ('security', 'lockout',                  '{"attempts":5,"minutes":30,"unlock":"timer"}', 'Lock after repeated failures; unlock after the minutes or by an admin ("timer"), or by an admin only ("admin")'),
  ('security', 'session',                  '{"idle_minutes":30,"absolute_hours":12,"keep_signed_in_days":14}', 'SEC-AUTH-007; keep_signed_in_days 0 = not allowed'),
  ('security', 'password',                 '{"min_length":8}', 'Minimum password length; leaked passwords are always refused'),
  ('security', 'backup_codes_allowed',     'true',  '10 single-use backup codes per person'),
  ('security', 'trusted_device_days',      '30',    'Client portal: skip the two-step check on a trusted device'),
  ('security', 'invite_valid_days',        '7',     'Invite links: 7 days, single use'),
  ('security', 'reset_link_minutes',       '30',    'Password reset link lifetime'),
  ('capacity', 'weights',                  '{"lead_matter":3,"support_matter":1.5,"open_task":0.25,"hearing":2,"meeting":0.5}', 'Workload weights (FR-060)'),
  ('capacity', 'thresholds',               '{"busy_pct":80,"over_pct":100}', 'Busy / over-capacity bands'),
  ('readiness','components',               '{"documents":40,"tasks":30,"assessment_approved":20,"team":10}', 'Readiness breakdown weights (FR-031)'),
  ('notifications', 'always_email',        '["legal_notice","hearing_date"]', 'Always also sent by email'),
  ('notifications', 'channels',            '["in_app","email"]', 'No WhatsApp sending'),
  ('portal',   'client_user_needs_firm_approval', 'true', 'New client users need firm approval'),
  ('portal',   'client_admin_can_invite',  'true',  'FR-069'),
  ('portal',   'show_lawyer_contact',      'false', 'FAQ Q97: show lawyer email / phone in the portal (firm decides)'),
  ('upload',   'limits',                   '{"max_mb":50,"types":["pdf","docx","xlsx","jpg","png","m4a"]}', 'NFR-017 baseline'),
  ('ai',       'external_training_allowed','false', 'AI-010: no training on client data')
ON DUPLICATE KEY UPDATE namespace = namespace;

-- Retention placeholders (NFR-018 OPEN: the firm must confirm durations) -------
INSERT INTO cfg_retention_policy (record_type, retain_months, basis, action_after, policy_ref) VALUES
  ('matter',        120, 'closed_at',   'review',       'TO CONFIRM with the firm'),
  ('document',      120, 'archived_at', 'review',       'TO CONFIRM with the firm'),
  ('audit_event',   84,  'occurred_at', 'archive_cold', 'TO CONFIRM with the firm'),
  ('notification',  13,'created_at',  'delete',       'TO CONFIRM with the firm'),
  ('login_event',   13,'occurred_at', 'delete',       'TO CONFIRM with the firm'),
  ('kn_usage_event',25,'occurred_at', 'delete',       'TO CONFIRM with the firm'),
  ('document_access_log', 84, 'occurred_at', 'archive_cold', 'TO CONFIRM with the firm'),
  ('outbox',        1,  'created_at',  'delete',       'Engineering default (1 month): published events only')
ON DUPLICATE KEY UPDATE record_type = record_type;
