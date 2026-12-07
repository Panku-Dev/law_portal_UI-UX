-- =============================================================================
-- Per-firm bootstrap: the firm database and its owner account
-- (DATABASE_DESIGN §7.1). Run by a MySQL admin once per firm, through
-- db/roles/apply.sh bootstrap <code>. Safe to run again.
-- -----------------------------------------------------------------------------
-- This file does not change anything by itself: it PRINTS the statements, and
-- apply.sh pipes them into a second mysql client. (GRANT and CREATE USER take
-- no variables, so the names are built as text, like psql's \gexec.)
-- Input: @firm = 'firm_<code>', checked by apply.sh and again below.
--
-- firm_<code>_owner@'%'
--   ALL PRIVILEGES on firm_<code>.* and nothing else. It applies the
--   migrations, so it is the DEFINER of every view, routine and trigger in the
--   firm database. It is created LOCKED and without a password; the migration
--   job unlocks it with a password from the secret manager, migrates, then
--   locks it again (apply.sh unlock-owner / lock-owner). A locked definer
--   still works: views, routines and triggers keep running as it.
-- =============================================================================

SELECT stmt
FROM (
  SELECT 1 AS ord, CONCAT('CREATE DATABASE IF NOT EXISTS `', @firm,
                          '` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;') AS stmt
  UNION ALL
  SELECT 2, CONCAT('CREATE USER IF NOT EXISTS ''', @firm, '_owner''@''%'' ACCOUNT LOCK;')
  UNION ALL
  SELECT 3, CONCAT('GRANT ALL PRIVILEGES ON `', @firm, '`.* TO ''', @firm, '_owner''@''%'';')
) s
WHERE @firm REGEXP '^firm_[a-z][a-z0-9_]{1,30}$'
ORDER BY ord;
