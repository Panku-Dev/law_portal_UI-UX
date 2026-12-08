-- =============================================================================
-- MIAKI CONTROL PLANE · 10 · Sample plans, plan modules and add-ons
-- Every price, quota and catalogue item here is SAMPLE data for local
-- development and testing; production catalogues are managed by Miaki.
-- Idempotent: safe to re-run (ON DUPLICATE KEY UPDATE leaves existing rows alone).
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- Plans (seats_included = 0; staff seats are purchased per subscription) ------
INSERT INTO plan (code, version, name, monthly_price, currency, seats_included, storage_gb, ai_credits, effective_from) VALUES
  ('core',         1, 'Core',         2500.00, 'BDT', 0,  50,     0, '2026-01-01'),
  ('professional', 1, 'Professional', 3500.00, 'BDT', 0, 100,  2000, '2026-01-01'),
  ('enterprise',   1, 'Enterprise',      0.00, 'BDT', 0, 500, 10000, '2026-01-01')   -- 0.00 = custom contract
ON DUPLICATE KEY UPDATE code = code;

-- Modules included in each plan -----------------------------------------------
INSERT INTO plan_module (plan_id, module_code)
SELECT p.id, m.module_code
FROM (VALUES
  ROW('core',         'crm_intake'),
  ROW('core',         'matters'),
  ROW('core',         'capacity'),
  ROW('core',         'client_portal'),
  ROW('core',         'compliance'),
  ROW('core',         'reporting'),
  ROW('professional', 'crm_intake'),
  ROW('professional', 'matters'),
  ROW('professional', 'knowledge'),
  ROW('professional', 'capacity'),
  ROW('professional', 'client_portal'),
  ROW('professional', 'compliance'),
  ROW('professional', 'reporting'),
  ROW('enterprise',   'crm_intake'),
  ROW('enterprise',   'matters'),
  ROW('enterprise',   'ai'),
  ROW('enterprise',   'knowledge'),
  ROW('enterprise',   'capacity'),
  ROW('enterprise',   'client_portal'),
  ROW('enterprise',   'compliance'),
  ROW('enterprise',   'reporting')
) AS m (plan_code, module_code)
JOIN plan p ON p.code = m.plan_code AND p.version = 1
ON DUPLICATE KEY UPDATE plan_id = plan_id;

-- Add-ons ---------------------------------------------------------------------
INSERT INTO addon (code, name, unit_price, unit) VALUES
  ('ai_legal_intelligence', 'AI Legal Intelligence', 1000.00, 'seat'),
  ('extra_storage_100gb',   'Extra Storage (100 GB)', 3000.00, '100gb')
ON DUPLICATE KEY UPDATE code = code;
