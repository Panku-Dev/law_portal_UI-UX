-- =============================================================================
-- FIRM SCHEMA · 12 · Notifications and business audit (shared capabilities)
-- Both are high-volume and time-ordered → monthly range partitions.
-- Old partitions are detached, exported to cold storage and dropped by the
-- retention job (never row-by-row DELETE). Requirements: FR-112..119,
-- NFR-015, SEC-004, SEC-013, ERR-009.
-- =============================================================================

CREATE TABLE ntf_notification (
  id             uuid        NOT NULL DEFAULT uuidv7(),
  created_at     timestamptz NOT NULL DEFAULT now(),
  event_type     text        NOT NULL,                     -- trigger: 'hearing.rescheduled', 'document.uploaded'
  recipient_id   uuid        NOT NULL,                     -- staff or portal user
  audience       text        NOT NULL CHECK (audience IN ('staff', 'client')),
  channel        text        NOT NULL CHECK (channel IN ('in_app', 'email')),
  severity       text        NOT NULL DEFAULT 'normal' CHECK (severity IN ('normal', 'critical')),
  title          text        NOT NULL,                     -- never contains restricted titles for others (SEC-AUTH-010)
  body           text,
  linked_type    text,
  linked_id      uuid,
  status         text        NOT NULL DEFAULT 'queued'
                 CHECK (status IN ('queued', 'sent', 'failed', 'read', 'acknowledged', 'cancelled')),
  scheduled_for  timestamptz NOT NULL DEFAULT now(),
  sent_at        timestamptz,
  read_at        timestamptz,
  acked_at       timestamptz,                              -- critical alerts stay until acknowledged
  attempts       smallint    NOT NULL DEFAULT 0,
  failure_reason text,
  dedupe_key     text,
  PRIMARY KEY (id, created_at),
  CHECK (status <> 'acknowledged' OR acked_at IS NOT NULL)
) PARTITION BY RANGE (created_at);
CREATE TABLE ntf_notification_default PARTITION OF ntf_notification DEFAULT;
CREATE INDEX ix_ntf_inbox     ON ntf_notification (recipient_id, created_at DESC) WHERE channel = 'in_app';
CREATE INDEX ix_ntf_unacked   ON ntf_notification (recipient_id) WHERE severity = 'critical' AND acked_at IS NULL;
CREATE INDEX ix_ntf_queue     ON ntf_notification (scheduled_for) WHERE status = 'queued';
CREATE INDEX ix_ntf_dedupe    ON ntf_notification (dedupe_key, created_at) WHERE dedupe_key IS NOT NULL;

-- User preferences within firm policy (FR-072). Legal notices and hearing dates
-- always go by email too: enforced by the notification service from cfg_setting.
CREATE TABLE ntf_preference (
  user_id    uuid        NOT NULL,
  event_type text        NOT NULL,                         -- '*' for the default
  channel    text        NOT NULL CHECK (channel IN ('in_app', 'email')),
  enabled    boolean     NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, event_type, channel)
);

-- ---------------------------------------------------------------------------
-- Business audit and matter timeline (FR-016, FR-117..119). Append-only to
-- every database role except the retention job (which drops whole partitions).
-- The Matter · Activity tab reads this table filtered by matter_id.
-- ---------------------------------------------------------------------------
CREATE TABLE aud_event (
  id           uuid        NOT NULL DEFAULT uuidv7(),
  occurred_at  timestamptz NOT NULL DEFAULT now(),
  category     text        NOT NULL CHECK (category IN ('security', 'access', 'sharing', 'ai', 'config',
                                                        'business', 'timeline', 'export')),
  action       text        NOT NULL,                       -- 'matter.status_changed', 'document.visibility_changed'
  actor_type   text        NOT NULL CHECK (actor_type IN ('staff', 'client', 'external', 'system', 'ai')),
  actor_id     uuid,
  actor_name   text,                                       -- snapshot; survives user archive
  entity_type  text        NOT NULL,
  entity_id    uuid,
  matter_id    uuid,                                       -- denormalised for the matter timeline
  client_id    uuid,
  summary      text        NOT NULL,                       -- human sentence shown in Activity
  before_data  jsonb,
  after_data   jsonb,
  reason       text,
  is_milestone boolean     NOT NULL DEFAULT false,
  request_id   text,
  ip           inet,
  user_agent   text,
  PRIMARY KEY (id, occurred_at)
) PARTITION BY RANGE (occurred_at);
CREATE TABLE aud_event_default PARTITION OF aud_event DEFAULT;
CREATE INDEX ix_aud_matter ON aud_event (matter_id, occurred_at DESC) WHERE matter_id IS NOT NULL;
CREATE INDEX ix_aud_entity ON aud_event (entity_type, entity_id, occurred_at DESC);
CREATE INDEX ix_aud_actor  ON aud_event (actor_id, occurred_at DESC);
CREATE INDEX ix_aud_cat    ON aud_event (category, occurred_at DESC);
SELECT sys_make_append_only('aud_event');

-- Tamper evidence: when a month closes the maintenance job writes a digest of
-- the partition here (row count + sha256 of ordered rows). Re-computing and
-- comparing proves nobody altered closed months.
CREATE TABLE aud_partition_seal (
  partition_name text        PRIMARY KEY,
  period_start   date        NOT NULL,
  row_count      bigint      NOT NULL,
  digest_sha256  text        NOT NULL,
  sealed_at      timestamptz NOT NULL DEFAULT now(),
  exported_ref   text,                                     -- cold-storage object once exported
  dropped_at     timestamptz
);
