-- =============================================================================
-- FIRM SCHEMA · 06 · Tasks and calendar (modules M2, M5)
-- Requirements: FR-015, FR-017, FR-024, FR-055, NFR-009, INT-003, FAQ Q48..Q49.
-- Tasks and events are never deleted: Cancel needs a reason.
-- =============================================================================

CREATE TABLE tsk_task (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  matter_id        uuid,                                   -- → mat_matter (soft). Required for matter tasks
  context_type     text        NOT NULL DEFAULT 'matter',  -- 'matter', 'obligation', 'client', 'intake'
  context_id       uuid        NOT NULL,
  title            text        NOT NULL,
  description      text,
  owner_id         uuid        NOT NULL,                   -- → iam_user (soft)
  due_at           timestamptz NOT NULL,
  priority         text        NOT NULL DEFAULT 'medium',  -- cfg_code 'priority'
  status           text        NOT NULL DEFAULT 'not_started'
                   CHECK (status IN ('not_started', 'in_progress', 'blocked', 'awaiting_client',
                                     'under_review', 'completed', 'cancelled')),
  client_visible   boolean     NOT NULL DEFAULT false,     -- shown to the client only via an approved client action
  client_action_id uuid,                                   -- → ptl_client_action (soft)
  event_id         uuid,                                   -- → cal_event when it is hearing preparation
  source           text        NOT NULL DEFAULT 'manual'
                   CHECK (source IN ('manual', 'template', 'ai_suggested', 'hearing_prep', 'compliance', 'system')),
  completed_at     timestamptz,
  completed_by     uuid,
  cancelled_reason text,
  cancelled_at     timestamptz,
  cancelled_by     uuid,
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  CHECK (context_type <> 'matter' OR (matter_id IS NOT NULL AND matter_id = context_id)),
  CHECK (status <> 'cancelled' OR (cancelled_reason IS NOT NULL AND cancelled_at IS NOT NULL)),
  CHECK (status <> 'completed' OR completed_at IS NOT NULL)
) WITH (fillfactor = 90);
CREATE INDEX ix_tsk_owner_open  ON tsk_task (owner_id, due_at) WHERE status NOT IN ('completed', 'cancelled');
CREATE INDEX ix_tsk_matter      ON tsk_task (matter_id, status, due_at);
CREATE INDEX ix_tsk_context     ON tsk_task (context_type, context_id);
CREATE INDEX ix_tsk_overdue     ON tsk_task (due_at) WHERE status NOT IN ('completed', 'cancelled');
SELECT sys_attach_std_triggers('tsk_task');

CREATE TABLE tsk_dependency (
  task_id            uuid NOT NULL REFERENCES tsk_task (id),
  depends_on_task_id uuid NOT NULL REFERENCES tsk_task (id),
  created_at         timestamptz NOT NULL DEFAULT now(),
  created_by         uuid,
  PRIMARY KEY (task_id, depends_on_task_id),
  CHECK (task_id <> depends_on_task_id)
);
CREATE INDEX ix_tsk_dependency_rev ON tsk_dependency (depends_on_task_id);

-- Calendar events: hearings, deadlines, meetings, compliance dates, leave.
-- Stored in UTC; displayed in Asia/Dhaka (NFR-009).
CREATE TABLE cal_event (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  event_type       text        NOT NULL,                   -- cfg_code 'event_type': hearing, deadline, meeting, compliance, internal
  title            text        NOT NULL,
  context_type     text,                                   -- 'matter', 'client', 'obligation' or null (internal meeting)
  context_id       uuid,
  matter_id        uuid,                                   -- → mat_matter (soft), denormalised for ACL
  starts_at        timestamptz NOT NULL,
  ends_at          timestamptz,
  all_day          boolean     NOT NULL DEFAULT false,
  location         text,
  court_info       jsonb,                                  -- court, bench, item no., judge
  client_visible   boolean     NOT NULL DEFAULT false,     -- portal shows date, time, place only
  status           text        NOT NULL DEFAULT 'scheduled'
                   CHECK (status IN ('scheduled', 'rescheduled', 'held', 'cancelled')),
  outcome          text,                                   -- cfg_code 'hearing_outcome'
  outcome_notes    text,                                   -- internal
  next_event_id    uuid        REFERENCES cal_event (id),  -- next hearing date created from the outcome
  cancelled_reason text,
  reminders        jsonb       NOT NULL DEFAULT '[]',      -- [{"offset":"P1D","channel":"email"}]
  external_sync    jsonb,                                  -- calendar provider ids (INT-003)
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  CHECK (ends_at IS NULL OR ends_at >= starts_at),
  CHECK (status <> 'cancelled' OR cancelled_reason IS NOT NULL),
  CHECK ((context_type IS NULL) = (context_id IS NULL))
);
CREATE INDEX ix_cal_event_range  ON cal_event (starts_at) WHERE status <> 'cancelled';
CREATE INDEX ix_cal_event_matter ON cal_event (matter_id, starts_at);
CREATE INDEX ix_cal_event_ctx    ON cal_event (context_type, context_id);
SELECT sys_attach_std_triggers('cal_event');

CREATE TABLE cal_event_participant (
  event_id         uuid NOT NULL REFERENCES cal_event (id),
  participant_type text NOT NULL CHECK (participant_type IN ('user', 'contact', 'external')),
  participant_id   uuid,
  display_name     text NOT NULL,
  response         text CHECK (response IN ('pending', 'accepted', 'declined')),
  PRIMARY KEY (event_id, participant_type, display_name)
);
CREATE INDEX ix_cal_participant_user ON cal_event_participant (participant_id) WHERE participant_type = 'user';

-- Reschedules, cancellations and outcomes shown on the Hearings tab.
CREATE TABLE cal_event_change (
  id          uuid        PRIMARY KEY DEFAULT uuidv7(),
  event_id    uuid        NOT NULL REFERENCES cal_event (id),
  change_type text        NOT NULL CHECK (change_type IN ('reschedule', 'cancel', 'outcome', 'edit')),
  old_values  jsonb,
  new_values  jsonb,
  reason      text,
  changed_by  uuid        NOT NULL,
  changed_at  timestamptz NOT NULL DEFAULT now(),
  CHECK (change_type NOT IN ('reschedule', 'cancel') OR reason IS NOT NULL)
);
CREATE INDEX ix_cal_event_change ON cal_event_change (event_id, changed_at);
SELECT sys_make_append_only('cal_event_change');

-- Availability and leave (manual or HR calendar sync) for the team calendar.
CREATE TABLE cal_availability (
  id           uuid        PRIMARY KEY DEFAULT uuidv7(),
  user_id      uuid        NOT NULL,                       -- → iam_user (soft)
  kind         text        NOT NULL CHECK (kind IN ('leave', 'training', 'out_of_office', 'court_day')),
  starts_on    date        NOT NULL,
  ends_on      date        NOT NULL,
  source       text        NOT NULL DEFAULT 'manual' CHECK (source IN ('manual', 'hr_sync')),
  external_ref text,
  note         text,
  created_at   timestamptz NOT NULL DEFAULT now(),
  created_by   uuid,
  cancelled_at timestamptz,
  CHECK (ends_on >= starts_on)
);
CREATE INDEX ix_cal_availability ON cal_availability (user_id, starts_on) WHERE cancelled_at IS NULL;
