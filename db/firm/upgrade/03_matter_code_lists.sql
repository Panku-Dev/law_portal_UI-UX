-- Code lists the matter close flow validates against (cfg_code 'matter_outcome' and 'closure_reason').
-- Idempotent; run as the firm owner on a firm created before these lists were seeded. Editable in Settings.
SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;
INSERT INTO cfg_code (list_code, code, label, semantic, tone, sort, attrs, is_system) VALUES
  ('matter_outcome', 'won',              'Won',              NULL, 'ok',      1, '{}', false),
  ('matter_outcome', 'settled',          'Settled',          NULL, 'info',    2, '{}', false),
  ('matter_outcome', 'lost',             'Lost',             NULL, 'bad',     3, '{}', false),
  ('matter_outcome', 'withdrawn',        'Withdrawn',        NULL, 'neutral', 4, '{}', false),
  ('matter_outcome', 'advice_delivered', 'Advice delivered', NULL, 'ok',      5, '{}', false),
  ('closure_reason', 'concluded',          'Matter concluded',   NULL, NULL, 1, '{}', false),
  ('closure_reason', 'client_instruction', 'Client instruction', NULL, NULL, 2, '{}', false),
  ('closure_reason', 'transferred_out',    'Transferred out',    NULL, NULL, 3, '{}', false),
  ('closure_reason', 'duplicate',          'Duplicate',          NULL, NULL, 4, '{}', false)
ON DUPLICATE KEY UPDATE code = code;
