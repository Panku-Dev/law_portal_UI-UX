-- =============================================================================
-- FIRM SCHEMA · 16 · Maintenance: dropping expired monthly partitions
-- -----------------------------------------------------------------------------
-- High-volume logs are range-partitioned by month. When they pass retention
-- they leave by DROP of a whole partition (cheap, no bloat), never by DELETE.
-- Only the firm's retention role may call this, and only when:
--   1. the table is one of the partitioned logs below and the partition is a
--      monthly child of it (never the DEFAULT partition);
--   2. an active retention policy for that record type says delete or
--      archive_cold, and the partition's upper bound + retain_for has passed;
--   3. an approved retention run (four-eyes, FR-024) covers the partition;
--   4. archive_cold: the partition is sealed in aud_partition_seal, exported
--      to cold storage, and its row count still matches the seal;
--   5. no active legal hold touches any row in it;
--   6. sys_outbox: every event in it has been published.
-- DETACH takes a short ACCESS EXCLUSIVE lock on the parent: run it in the
-- maintenance window. (DETACH ... CONCURRENTLY cannot run inside a function.)
-- =============================================================================

SELECT set_config('search_path', current_schema() || ', public, pg_temp', false);

CREATE FUNCTION sys_drop_expired_partition(p_partition regclass, p_run_id uuid)
RETURNS text
LANGUAGE plpgsql SECURITY DEFINER
SET search_path FROM CURRENT AS $$
DECLARE
  v_schema  text := current_schema();       -- pinned: the firm schema this file was applied to
  v_part    text;
  v_parent  text;
  v_bound   text;
  v_upper   timestamptz;
  v_type    text;
  v_holds   jsonb;                           -- {"user":["user_id"], "matter":["matter_id"], ...}
  pol       cfg_retention_policy%ROWTYPE;
  run       retention_run%ROWTYPE;
  seal      aud_partition_seal%ROWTYPE;
  v_rows    bigint;
  h         record;
  v_col     text;
  v_hit     boolean;
BEGIN
  -- 1. Which partition, of which parent, in this firm's schema?
  SELECT c.relname, pc.relname, pg_get_expr(c.relpartbound, c.oid)
    INTO v_part, v_parent, v_bound
  FROM pg_class c
  JOIN pg_namespace n ON n.oid = c.relnamespace
  JOIN pg_inherits i  ON i.inhrelid = c.oid
  JOIN pg_class pc    ON pc.oid = i.inhparent
  WHERE c.oid = p_partition AND n.nspname = v_schema AND c.relispartition;
  IF v_part IS NULL THEN
    RAISE EXCEPTION '% is not a partition in schema %', p_partition, v_schema;
  END IF;

  SELECT x.record_type, x.holds INTO v_type, v_holds
  FROM (VALUES
    ('aud_event',        'audit_event',         '{"matter":["matter_id"],"client":["client_id"],"user":["actor_id"],"document":["entity_id"]}'::jsonb),
    ('doc_access_log',   'document_access_log', '{"document":["document_id"],"user":["user_id"]}'::jsonb),
    ('iam_login_event',  'login_event',         '{"user":["user_id"]}'::jsonb),
    ('ntf_notification', 'notification',        '{"user":["recipient_id"],"matter":["linked_id"],"document":["linked_id"]}'::jsonb),
    ('kn_usage_event',   'kn_usage_event',      '{"user":["user_id"]}'::jsonb),
    ('sys_outbox',       'outbox',              '{}'::jsonb)
  ) AS x (parent, record_type, holds)
  WHERE x.parent = v_parent;
  IF v_type IS NULL THEN
    RAISE EXCEPTION '% is not a partitioned log that may be dropped', v_parent;
  END IF;
  IF v_bound IS NULL OR v_bound = 'DEFAULT' THEN
    RAISE EXCEPTION 'The DEFAULT partition is never dropped; move its rows into monthly partitions first';
  END IF;
  v_upper := substring(v_bound FROM 'TO \(''([^'']+)''\)')::timestamptz;

  -- 2. Retention policy
  SELECT * INTO pol FROM cfg_retention_policy WHERE record_type = v_type AND status = 'active';
  IF NOT FOUND OR pol.action_after NOT IN ('delete', 'archive_cold') THEN
    RAISE EXCEPTION 'No active delete / archive policy for %', v_type;
  END IF;
  IF v_upper + pol.retain_for > now() THEN
    RAISE EXCEPTION '% is still inside retention until %', v_part, v_upper + pol.retain_for;
  END IF;

  -- 3. Approved run that covers this partition
  SELECT * INTO run FROM retention_run WHERE id = p_run_id FOR UPDATE;
  IF NOT FOUND OR run.record_type <> v_type OR run.status NOT IN ('approved', 'running') OR run.cutoff < v_upper THEN
    RAISE EXCEPTION 'Retention run % does not approve dropping %', p_run_id, v_part;
  END IF;

  -- 4. Cold archive first, and the archive still matches the data
  IF pol.action_after = 'archive_cold' THEN
    SELECT * INTO seal FROM aud_partition_seal WHERE partition_name = v_part FOR UPDATE;
    IF NOT FOUND OR seal.exported_ref IS NULL OR seal.dropped_at IS NOT NULL THEN
      RAISE EXCEPTION '% must be sealed and exported to cold storage before it is dropped', v_part;
    END IF;
    EXECUTE format('SELECT count(*) FROM %I.%I', v_schema, v_part) INTO v_rows;
    IF v_rows <> seal.row_count THEN
      RAISE EXCEPTION '% has % rows but was sealed with %; re-seal and re-export', v_part, v_rows, seal.row_count;
    END IF;
  END IF;

  -- 5. Legal holds (FR-024: a hold always wins over retention)
  FOR h IN
    SELECT scope_type, array_agg(scope_id) AS ids
    FROM legal_hold WHERE released_at IS NULL
    GROUP BY scope_type
  LOOP
    FOR v_col IN SELECT jsonb_array_elements_text(coalesce(v_holds -> h.scope_type, '[]'::jsonb)) LOOP
      EXECUTE format('SELECT EXISTS (SELECT 1 FROM %I.%I WHERE %I = ANY ($1))', v_schema, v_part, v_col)
        INTO v_hit USING h.ids;
      IF v_hit THEN
        RAISE EXCEPTION '% holds rows under an active legal hold (%); it cannot be dropped', v_part, h.scope_type;
      END IF;
    END LOOP;
  END LOOP;

  -- 6. Outbox: nothing unpublished may be lost
  IF v_parent = 'sys_outbox' THEN
    EXECUTE format('SELECT EXISTS (SELECT 1 FROM %I.%I WHERE published_at IS NULL)', v_schema, v_part) INTO v_hit;
    IF v_hit THEN
      RAISE EXCEPTION '% still has unpublished events', v_part;
    END IF;
  END IF;

  EXECUTE format('ALTER TABLE %I.%I DETACH PARTITION %I.%I', v_schema, v_parent, v_schema, v_part);
  EXECUTE format('DROP TABLE %I.%I', v_schema, v_part);

  IF pol.action_after = 'archive_cold' THEN
    UPDATE aud_partition_seal SET dropped_at = now() WHERE partition_name = v_part;
  END IF;
  UPDATE retention_run
     SET processed_count = coalesce(processed_count, 0) + coalesce(v_rows, 0),
         status = CASE WHEN status = 'approved' THEN 'running' ELSE status END,
         started_at = coalesce(started_at, now())
   WHERE id = run.id;

  INSERT INTO aud_event (category, action, actor_type, entity_type, summary, after_data, reason)
  VALUES ('config', 'retention.partition_dropped', 'system', 'retention_run', format('Dropped %s (%s)', v_part, v_type),
          jsonb_build_object('partition', v_part, 'parent', v_parent, 'upper_bound', v_upper,
                             'run_id', run.id, 'action', pol.action_after, 'sealed_rows', v_rows),
          pol.policy_ref);
  RETURN v_part;
END $$;

-- Partitions that are past retention now, for the retention worker to list in
-- a run before a second person approves it.
CREATE VIEW sys_v_expired_partitions AS
  SELECT pc.relname AS parent, c.relname AS partition, p.record_type, p.action_after,
         substring(pg_get_expr(c.relpartbound, c.oid) FROM 'TO \(''([^'']+)''\)')::timestamptz AS upper_bound,
         p.retain_for,
         s.exported_ref IS NOT NULL AS exported
  FROM pg_class c
  JOIN pg_inherits i  ON i.inhrelid = c.oid
  JOIN pg_class pc    ON pc.oid = i.inhparent
  JOIN (VALUES ('aud_event', 'audit_event'), ('doc_access_log', 'document_access_log'),
               ('iam_login_event', 'login_event'), ('ntf_notification', 'notification'),
               ('kn_usage_event', 'kn_usage_event'), ('sys_outbox', 'outbox')) AS m (parent, record_type)
    ON m.parent = pc.relname
  JOIN cfg_retention_policy p ON p.record_type = m.record_type AND p.status = 'active'
                             AND p.action_after IN ('delete', 'archive_cold')
  LEFT JOIN aud_partition_seal s ON s.partition_name = c.relname AND s.dropped_at IS NULL
  -- 'cfg_retention_policy'::regclass is bound when the view is created, so the
  -- view always lists this firm's schema, whatever the caller's search_path.
  WHERE c.relnamespace = (SELECT relnamespace FROM pg_class WHERE oid = 'cfg_retention_policy'::regclass)
    AND pg_get_expr(c.relpartbound, c.oid) <> 'DEFAULT'
    AND substring(pg_get_expr(c.relpartbound, c.oid) FROM 'TO \(''([^'']+)''\)')::timestamptz + p.retain_for <= now();
