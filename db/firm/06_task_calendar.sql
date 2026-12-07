-- =============================================================================
-- FIRM DATABASE · 06 · Tasks and calendar (modules M2, M5)
-- Requirements: FR-015, FR-017, FR-024, FR-055, NFR-009, INT-003, FAQ Q48..Q49.
-- Tasks and events are never deleted: Cancel needs a reason.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE tsk_task (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id        BINARY(16),                                   -- → mat_matter (soft). Required for matter tasks
  context_type     VARCHAR(64)   NOT NULL DEFAULT 'matter',  -- 'matter', 'obligation', 'client', 'intake'
  context_id       BINARY(16)    NOT NULL,
  title            VARCHAR(300)  NOT NULL,
  description      TEXT,
  owner_id         BINARY(16)    NOT NULL,                   -- → iam_user (soft)
  due_at           DATETIME(6)   NOT NULL,
  priority         VARCHAR(64)   NOT NULL DEFAULT 'medium',  -- cfg_code 'priority'
  status           VARCHAR(64)   NOT NULL DEFAULT 'not_started'
                   CHECK (status IN ('not_started', 'in_progress', 'blocked', 'awaiting_client',
                                     'under_review', 'completed', 'cancelled')),
  visibility       VARCHAR(64)   NOT NULL DEFAULT 'internal'
                   CHECK (visibility IN ('internal', 'client_visible', 'restricted')),   -- client sees it only via an approved client action
  client_action_id BINARY(16),                                   -- → ptl_client_action (soft)
  event_id         BINARY(16),                                   -- → cal_event when it is hearing preparation
  source           VARCHAR(64)   NOT NULL DEFAULT 'manual'
                   CHECK (source IN ('manual', 'template', 'ai_suggested', 'hearing_prep', 'compliance', 'system')),
  completed_at     DATETIME(6),
  completed_by     BINARY(16),
  cancelled_reason VARCHAR(1000),
  cancelled_at     DATETIME(6),
  cancelled_by     BINARY(16),
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  CHECK (context_type <> 'matter' OR (matter_id IS NOT NULL AND matter_id = context_id)),
  CHECK (status <> 'cancelled' OR (cancelled_reason IS NOT NULL AND cancelled_at IS NOT NULL)),
  CHECK (status <> 'completed' OR completed_at IS NOT NULL)
);
CREATE INDEX ix_tsk_owner_open  ON tsk_task (owner_id, due_at);
CREATE INDEX ix_tsk_matter      ON tsk_task (matter_id, status, due_at);
CREATE INDEX ix_tsk_context     ON tsk_task (context_type, context_id);
CREATE INDEX ix_tsk_overdue     ON tsk_task (status, due_at);   -- open / overdue work
CREATE TRIGGER tsk_task_no_delete BEFORE DELETE ON tsk_task FOR EACH ROW CALL sys_forbid_delete('tsk_task');

CREATE TABLE tsk_dependency (
  task_id            BINARY(16)  NOT NULL,
  depends_on_task_id BINARY(16)  NOT NULL,
  created_at         DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by         BINARY(16),
  PRIMARY KEY (task_id, depends_on_task_id),
  CHECK (task_id <> depends_on_task_id),
  FOREIGN KEY (task_id) REFERENCES tsk_task (id),
  FOREIGN KEY (depends_on_task_id) REFERENCES tsk_task (id)
);
CREATE INDEX ix_tsk_dependency_rev ON tsk_dependency (depends_on_task_id);

-- A task can never (indirectly) wait for itself.
DELIMITER $$
CREATE TRIGGER tsk_dependency_no_cycle BEFORE INSERT ON tsk_dependency FOR EACH ROW
BEGIN
  IF EXISTS (WITH RECURSIVE upstream (id) AS (
               SELECT NEW.depends_on_task_id
               UNION
               SELECT d.depends_on_task_id FROM tsk_dependency d JOIN upstream u ON d.task_id = u.id)
             SELECT 1 FROM upstream WHERE id = NEW.task_id) THEN
    SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'This dependency would make the task wait for itself';
  END IF;
END$$
CREATE TRIGGER tsk_dependency_no_rewire BEFORE UPDATE ON tsk_dependency FOR EACH ROW
BEGIN
  IF NOT (NEW.task_id <=> OLD.task_id AND NEW.depends_on_task_id <=> OLD.depends_on_task_id) THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'Remove the dependency and add a new one';
  END IF;
END$$
DELIMITER ;

-- Calendar events: hearings, deadlines, meetings, compliance dates, leave.
-- Stored in UTC; displayed in Asia/Dhaka (NFR-009).
CREATE TABLE cal_event (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  event_type       VARCHAR(100)  NOT NULL,                   -- cfg_code 'event_type': hearing, deadline, meeting, compliance, internal
  title            VARCHAR(300)  NOT NULL,
  context_type     VARCHAR(64),                                   -- 'matter', 'client', 'obligation' or null (internal meeting)
  context_id       BINARY(16),
  matter_id        BINARY(16),                                   -- → mat_matter (soft), denormalised for ACL
  starts_at        DATETIME(6)   NOT NULL,                   -- UTC; for all-day events the firm-local midnight, for ordering
  ends_at          DATETIME(6),
  all_day          BOOLEAN       NOT NULL DEFAULT false,
  start_date       DATE,                                     -- all-day events: the calendar dates themselves, in the
  end_date         DATE,                                     -- firm's time zone (a UTC time would shift the day)
  location         VARCHAR(255),
  court_info       JSON,                                  -- court, bench, item no., judge
  visibility       VARCHAR(64)   NOT NULL DEFAULT 'internal'
                   CHECK (visibility IN ('internal', 'client_visible', 'restricted')),   -- portal shows type, date, time, place only
  status           VARCHAR(64)   NOT NULL DEFAULT 'scheduled'
                   CHECK (status IN ('scheduled', 'rescheduled', 'held', 'cancelled')),
  outcome          VARCHAR(64),                                   -- cfg_code 'hearing_outcome'
  outcome_notes    TEXT,                                   -- internal
  next_event_id    BINARY(16),  -- next hearing date created from the outcome
  cancelled_reason VARCHAR(1000),
  reminders        JSON          NOT NULL DEFAULT (JSON_ARRAY()),      -- [{"offset":"P1D","channel":"email"}]
  external_sync    JSON,                                  -- calendar provider ids (INT-003)
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  CHECK (ends_at IS NULL OR ends_at >= starts_at),
  CHECK (all_day = (start_date IS NOT NULL)),
  CHECK (end_date IS NULL OR (start_date IS NOT NULL AND end_date >= start_date)),
  CHECK (status <> 'cancelled' OR cancelled_reason IS NOT NULL),
  CHECK ((context_type IS NULL) = (context_id IS NULL)),
  FOREIGN KEY (next_event_id) REFERENCES cal_event (id)
);
CREATE INDEX ix_cal_event_range  ON cal_event (starts_at);
CREATE INDEX ix_cal_event_matter ON cal_event (matter_id, starts_at);
CREATE INDEX ix_cal_event_ctx    ON cal_event (context_type, context_id);
CREATE TRIGGER cal_event_no_delete BEFORE DELETE ON cal_event FOR EACH ROW CALL sys_forbid_delete('cal_event');

CREATE TABLE cal_event_participant (
  id               BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  event_id         BINARY(16)   NOT NULL,
  participant_type VARCHAR(64)  NOT NULL CHECK (participant_type IN ('user', 'contact', 'external')),
  participant_id   BINARY(16),
  display_name     VARCHAR(300) NOT NULL,
  response         VARCHAR(64)  CHECK (response IN ('pending', 'accepted', 'declined')),
  UNIQUE (event_id, participant_type, participant_id),   -- known people once; externals (no id) may share a name
  FOREIGN KEY (event_id) REFERENCES cal_event (id)
);
CREATE INDEX ix_cal_participant_user ON cal_event_participant (participant_id);

-- Reschedules, cancellations and outcomes shown on the Hearings tab.
CREATE TABLE cal_event_change (
  id          BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  event_id    BINARY(16)    NOT NULL,
  change_type VARCHAR(64)   NOT NULL CHECK (change_type IN ('reschedule', 'cancel', 'outcome', 'edit')),
  old_values  JSON,
  new_values  JSON,
  reason      VARCHAR(1000),
  changed_by  BINARY(16)    NOT NULL,
  changed_at  DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  CHECK (change_type NOT IN ('reschedule', 'cancel') OR reason IS NOT NULL),
  FOREIGN KEY (event_id) REFERENCES cal_event (id)
);
CREATE INDEX ix_cal_event_change ON cal_event_change (event_id, changed_at);
CREATE TRIGGER cal_event_change_no_update BEFORE UPDATE ON cal_event_change FOR EACH ROW CALL sys_append_only('cal_event_change');
CREATE TRIGGER cal_event_change_no_delete BEFORE DELETE ON cal_event_change FOR EACH ROW CALL sys_append_only('cal_event_change');

-- Availability and leave (manual or HR calendar sync) for the team calendar.
CREATE TABLE cal_availability (
  id           BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  user_id      BINARY(16)   NOT NULL,                       -- → iam_user (soft)
  kind         VARCHAR(64)  NOT NULL CHECK (kind IN ('leave', 'training', 'out_of_office', 'court_day')),
  starts_on    DATE         NOT NULL,
  ends_on      DATE         NOT NULL,
  source       VARCHAR(64)  NOT NULL DEFAULT 'manual' CHECK (source IN ('manual', 'hr_sync')),
  external_ref VARCHAR(255),
  note         TEXT,
  created_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by   BINARY(16),
  cancelled_at DATETIME(6),
  CHECK (ends_on >= starts_on)
);
CREATE INDEX ix_cal_availability ON cal_availability (user_id, starts_on);
