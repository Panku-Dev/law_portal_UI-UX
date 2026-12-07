-- =============================================================================
-- FIRM DATABASE · 16 · Maintenance: dropping expired monthly partitions
-- -----------------------------------------------------------------------------
-- High-volume logs are range-partitioned by month (pYYYYMM + pmax). When they
-- pass retention they leave by ALTER TABLE ... DROP PARTITION (instant, no
-- bloat), never by DELETE. Only the firm's retention role may call this, and
-- only when:
--   1. the table is one of the partitioned logs below and the partition is a
--      monthly partition of it (never pmax);
--   2. an active retention policy for that record type says delete or
--      archive_cold, and the partition's upper bound + retain_months has passed;
--   3. an approved retention run (four-eyes, FR-024) covers the partition;
--   4. archive_cold: the partition is sealed in aud_partition_seal
--      (partition_name = '<table>.<partition>'), exported to cold storage, and
--      its row count still matches the seal;
--   5. no active legal hold touches any row in it;
--   6. sys_outbox: every event in it has been published.
-- DROP PARTITION takes a short metadata lock on the table: run it in the
-- maintenance window. DDL commits implicitly, so the bookkeeping after the
-- drop is its own transaction.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

DELIMITER $$

CREATE FUNCTION sys_i_partition_record_type(p_table VARCHAR(64)) RETURNS VARCHAR(64)
  DETERMINISTIC NO SQL
BEGIN
  RETURN CASE p_table
           WHEN 'aud_event'        THEN 'audit_event'
           WHEN 'doc_access_log'   THEN 'document_access_log'
           WHEN 'iam_login_event'  THEN 'login_event'
           WHEN 'ntf_notification' THEN 'notification'
           WHEN 'kn_usage_event'   THEN 'kn_usage_event'
           WHEN 'sys_outbox'       THEN 'outbox'
         END;
END$$

CREATE PROCEDURE sys_drop_expired_partition(IN p_table VARCHAR(64), IN p_partition VARCHAR(64), IN p_run_id BINARY(16))
  SQL SECURITY DEFINER
BEGIN
  DECLARE v_type       VARCHAR(64) DEFAULT sys_i_partition_record_type(p_table);
  DECLARE v_seal_name  VARCHAR(200) DEFAULT CONCAT(p_table, '.', p_partition);
  DECLARE v_desc       VARCHAR(100);
  DECLARE v_upper      DATETIME;
  DECLARE v_months     SMALLINT;
  DECLARE v_action     VARCHAR(64);
  DECLARE v_ref        VARCHAR(255);
  DECLARE v_run_found  BINARY(16);
  DECLARE v_run_type   VARCHAR(64);
  DECLARE v_run_status VARCHAR(64);
  DECLARE v_cutoff     DATETIME(6);
  DECLARE v_seal_rows  BIGINT;
  DECLARE v_exported   VARCHAR(255);
  DECLARE v_seal_found VARCHAR(255);
  DECLARE v_dropped    DATETIME(6);
  DECLARE v_rows       BIGINT;
  DECLARE v_scope      VARCHAR(64);
  DECLARE v_col        VARCHAR(64);
  DECLARE v_done       BOOLEAN DEFAULT FALSE;
  DECLARE c_holds CURSOR FOR
    SELECT m.scope_type, m.col
    FROM (VALUES
      ROW('aud_event',        'matter',   'matter_id'),
      ROW('aud_event',        'client',   'client_id'),
      ROW('aud_event',        'user',     'actor_id'),
      ROW('aud_event',        'document', 'entity_id'),
      ROW('doc_access_log',   'matter',   'matter_id'),
      ROW('doc_access_log',   'document', 'document_id'),
      ROW('doc_access_log',   'user',     'user_id'),
      ROW('iam_login_event',  'user',     'user_id'),
      ROW('ntf_notification', 'user',     'recipient_id'),
      ROW('ntf_notification', 'matter',   'linked_id'),
      ROW('ntf_notification', 'document', 'linked_id'),
      ROW('kn_usage_event',   'user',     'user_id')
    ) AS m (tbl, scope_type, col)
    WHERE m.tbl = p_table;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

  -- 1. Which partition, of which log, in this firm's database?
  IF v_type IS NULL THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Not a partitioned log that may be dropped';
  END IF;
  SELECT PARTITION_DESCRIPTION INTO v_desc
  FROM information_schema.PARTITIONS
  WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = p_table AND PARTITION_NAME = p_partition;
  IF v_desc IS NULL THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'No such partition';
  END IF;
  IF p_partition = 'pmax' OR v_desc = 'MAXVALUE' THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'The pmax partition is never dropped';
  END IF;
  SET v_upper = CAST(REPLACE(v_desc, '''', '') AS DATETIME);

  -- 2. Retention policy
  SELECT retain_months, action_after, policy_ref INTO v_months, v_action, v_ref
  FROM cfg_retention_policy WHERE record_type = v_type AND status = 'active';
  IF v_months IS NULL OR v_action NOT IN ('delete', 'archive_cold') THEN
    SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'No active delete / archive policy for this log';
  END IF;
  IF DATE_ADD(v_upper, INTERVAL v_months MONTH) > NOW() THEN
    SET @sys_msg = CONCAT(v_seal_name, ' is still inside retention until ', DATE_ADD(v_upper, INTERVAL v_months MONTH));
    SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = @sys_msg;
  END IF;

  -- 3. Approved run that covers this partition
  SELECT id, record_type, status, cutoff INTO v_run_found, v_run_type, v_run_status, v_cutoff
  FROM retention_run WHERE id = p_run_id;
  IF v_run_found IS NULL OR v_run_type <> v_type OR v_run_status NOT IN ('approved', 'running') OR v_cutoff < v_upper THEN
    SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'This retention run does not approve dropping the partition';
  END IF;

  -- 4. Cold archive first, and the archive still matches the data
  IF v_action = 'archive_cold' THEN
    SELECT partition_name, row_count, exported_ref, dropped_at INTO v_seal_found, v_seal_rows, v_exported, v_dropped
    FROM aud_partition_seal WHERE partition_name = v_seal_name;
    IF v_seal_found IS NULL OR v_exported IS NULL OR v_dropped IS NOT NULL THEN
      SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'Seal and export the partition to cold storage before dropping it';
    END IF;
    SET @sys_sql = CONCAT('SELECT COUNT(*) INTO @sys_rows FROM `', p_table, '` PARTITION (`', p_partition, '`)');
    PREPARE st FROM @sys_sql; EXECUTE st; DEALLOCATE PREPARE st;
    SET v_rows = @sys_rows;
    IF v_rows <> v_seal_rows THEN
      SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'Row count no longer matches the seal; re-seal and re-export';
    END IF;
  END IF;

  -- 5. Legal holds (FR-024: a hold always wins over retention)
  SET v_done = FALSE;
  OPEN c_holds;
  holds: LOOP
    FETCH c_holds INTO v_scope, v_col;
    IF v_done THEN LEAVE holds; END IF;
    SET @sys_scope = v_scope;
    SET @sys_sql = CONCAT('SELECT EXISTS (SELECT 1 FROM `', p_table, '` PARTITION (`', p_partition, '`) x ',
                          'WHERE x.`', v_col, '` IN (SELECT h.scope_id FROM legal_hold h ',
                          'WHERE h.released_at IS NULL AND h.scope_type = ?)) INTO @sys_hit');
    PREPARE st FROM @sys_sql; EXECUTE st USING @sys_scope; DEALLOCATE PREPARE st;
    IF @sys_hit THEN
      CLOSE c_holds;
      SET @sys_msg = CONCAT(v_seal_name, ' holds rows under an active legal hold (', v_scope, '); it cannot be dropped');
      SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = @sys_msg;
    END IF;
  END LOOP;
  CLOSE c_holds;

  -- 6. Outbox: nothing unpublished may be lost
  IF p_table = 'sys_outbox' THEN
    SET @sys_sql = CONCAT('SELECT EXISTS (SELECT 1 FROM sys_outbox PARTITION (`', p_partition,
                          '`) WHERE published_at IS NULL) INTO @sys_hit');
    PREPARE st FROM @sys_sql; EXECUTE st; DEALLOCATE PREPARE st;
    IF @sys_hit THEN
      SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = 'The partition still has unpublished outbox events';
    END IF;
  END IF;

  SET @sys_sql = CONCAT('ALTER TABLE `', p_table, '` DROP PARTITION `', p_partition, '`');
  PREPARE st FROM @sys_sql; EXECUTE st; DEALLOCATE PREPARE st;

  START TRANSACTION;
  IF v_action = 'archive_cold' THEN
    UPDATE aud_partition_seal SET dropped_at = NOW(6) WHERE partition_name = v_seal_name;
  END IF;
  UPDATE retention_run
     SET processed_count = COALESCE(processed_count, 0) + COALESCE(v_rows, 0),
         status     = IF(status = 'approved', 'running', status),
         started_at = COALESCE(started_at, NOW(6))
   WHERE id = p_run_id;
  INSERT INTO aud_event (category, action, actor_type, entity_type, entity_id, summary, after_data, reason)
  VALUES ('config', 'retention.partition_dropped', 'system', 'retention_run', p_run_id,
          CONCAT('Dropped ', v_seal_name, ' (', v_type, ')'),
          JSON_OBJECT('partition', v_seal_name, 'upper_bound', v_upper, 'action', v_action, 'sealed_rows', v_rows),
          v_ref);
  COMMIT;
END$$

-- Monthly partitions past retention now, for the retention worker to list in a
-- run before a second person approves it. (A procedure, not a view: inside a
-- routine DATABASE() is the firm database the routine belongs to.)
CREATE PROCEDURE sys_list_expired_partitions()
  READS SQL DATA SQL SECURITY DEFINER
BEGIN
  SELECT p.TABLE_NAME AS log_table, p.PARTITION_NAME AS partition_name, r.record_type, r.action_after,
         CAST(REPLACE(p.PARTITION_DESCRIPTION, '''', '') AS DATETIME) AS upper_bound,
         r.retain_months,
         s.exported_ref IS NOT NULL AS exported,
         p.TABLE_ROWS AS approx_rows
  FROM information_schema.PARTITIONS p
  JOIN cfg_retention_policy r
    ON r.record_type = sys_i_partition_record_type(p.TABLE_NAME)
   AND r.status = 'active' AND r.action_after IN ('delete', 'archive_cold')
  LEFT JOIN aud_partition_seal s
    ON s.partition_name = CONCAT(p.TABLE_NAME, '.', p.PARTITION_NAME) AND s.dropped_at IS NULL
  WHERE p.TABLE_SCHEMA = DATABASE()
    AND p.PARTITION_NAME <> 'pmax'
    AND DATE_ADD(CAST(REPLACE(p.PARTITION_DESCRIPTION, '''', '') AS DATETIME), INTERVAL r.retain_months MONTH) <= NOW()
  ORDER BY p.TABLE_NAME, p.PARTITION_NAME;
END$$

DELIMITER ;
