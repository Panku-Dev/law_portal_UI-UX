-- =============================================================================
-- FIRM DATABASE · 05 · Matter and case management (module M2)
-- Lifecycle (DESIGN_GUIDE §5.2): Intake → Assessment → Preparation → Active →
-- Completed → Closed, plus Cancelled. Awaiting client, Hearing scheduled and
-- On hold are temporary sub-statuses shown on the current stage.
-- Requirements: FR-012..025, FR-056, FR-059, SEC-AUTH-005, FAQ Q41..Q50.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE mat_matter (
  id                  BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_no           VARCHAR(64)   NOT NULL UNIQUE,         -- MTR-2026-0142
  client_id           BINARY(16)    NOT NULL,                -- → crm_client (soft)
  title               VARCHAR(300)  NOT NULL,
  client_title        VARCHAR(300),                                -- client-facing title for the portal (optional)
  matter_type_id      BINARY(16)    NOT NULL,                -- → cfg_matter_type
  practice_area_id    BINARY(16)    NOT NULL,                -- → cfg_practice_area
  jurisdiction        VARCHAR(255),
  forum               VARCHAR(255),                                -- court / tribunal / authority
  case_ref            VARCHAR(255),                                -- court case number
  stage               VARCHAR(64)   NOT NULL DEFAULT 'intake'
                      CHECK (stage IN ('intake', 'assessment', 'preparation', 'active', 'completed', 'closed', 'cancelled')),
  sub_status          VARCHAR(64)   CHECK (sub_status IN ('awaiting_client', 'hearing_scheduled', 'on_hold')),
  priority            VARCHAR(64)   NOT NULL,                -- cfg_code 'priority' (high / medium / low)
  confidentiality     VARCHAR(64)   NOT NULL DEFAULT 'standard' CHECK (confidentiality IN ('standard', 'restricted')),
  lead_user_id        BINARY(16),                                -- kept in step with the active Lead in mat_team_member by trigger
  intake_id           BINARY(16),                                -- → int_request (soft): provenance (FR-008)
  opened_at           DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  completed_at        DATETIME(6),
  completion_result   TEXT,                                        -- result of the legal work (step 1 of close)
  closed_at           DATETIME(6),
  outcome             VARCHAR(64),                                -- cfg_code 'matter_outcome'
  closure_reason      VARCHAR(1000),                                -- cfg_code 'closure_reason'
  reopened_count      SMALLINT      NOT NULL DEFAULT 0,
  readiness_score     DECIMAL(5,2) CHECK (readiness_score BETWEEN 0 AND 100),
  readiness_breakdown JSON,                               -- transparent components (FR-031); not likelihood of success
  readiness_at        DATETIME(6),
  next_date           DATETIME(6),                         -- denormalised from cal_event for lists and boards
  issue_tags          JSON                  CHECK (JSON_TYPE(issue_tags) = 'ARRAY'),  -- NULL = no tags (see ix_mat_matter_tags)
  attrs               JSON          NOT NULL DEFAULT (JSON_OBJECT()),   -- practice-area-specific mandatory fields
  retention_until     DATE,
  created_at          DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by          BINARY(16),
  updated_at          DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by          BINARY(16),
  row_version         INTEGER       NOT NULL DEFAULT 1,
  archived_at         DATETIME(6),
  archived_by         BINARY(16),
  archive_reason      VARCHAR(1000),
  -- SRS §6.1: Assessment may go On Hold; the other sub-statuses belong to Preparation / Active.
  CHECK (sub_status IS NULL OR stage IN ('preparation', 'active') OR (stage = 'assessment' AND sub_status = 'on_hold')),
  CHECK (stage NOT IN ('completed', 'closed') OR completed_at IS NOT NULL),
  CHECK (stage <> 'closed' OR (closed_at IS NOT NULL AND outcome IS NOT NULL))
);
CREATE INDEX ix_mat_matter_client   ON mat_matter (client_id);
CREATE INDEX ix_mat_matter_lead     ON mat_matter (lead_user_id, stage);
CREATE INDEX ix_mat_matter_stage    ON mat_matter (stage, sub_status, priority);
CREATE INDEX ix_mat_matter_practice ON mat_matter (practice_area_id, stage);
CREATE INDEX ix_mat_matter_next     ON mat_matter (next_date);
CREATE FULLTEXT INDEX ft_mat_matter ON mat_matter (matter_no, title, case_ref, forum);
-- Multi-valued index: WHERE 'tag' MEMBER OF (issue_tags). MySQL 8.4 rejects a
-- column DEFAULT (or a trigger-set value) on a column with a multi-valued index
-- (error 3903), so the tag columns are nullable: NULL means no tags.
CREATE INDEX ix_mat_matter_tags ON mat_matter ((CAST(issue_tags AS CHAR(100) ARRAY)));
CREATE TRIGGER mat_matter_no_delete BEFORE DELETE ON mat_matter FOR EACH ROW CALL sys_forbid_delete('mat_matter');

-- Every stage / sub-status change with reason (FR-014). Append-only.
CREATE TABLE mat_status_history (
  id         BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id  BINARY(16)    NOT NULL,
  from_stage VARCHAR(255),
  from_sub   VARCHAR(255),
  to_stage   VARCHAR(255)  NOT NULL,
  to_sub     VARCHAR(255),
  reason     VARCHAR(1000) NOT NULL,
  changed_by BINARY(16)    NOT NULL,
  changed_at DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  FOREIGN KEY (matter_id) REFERENCES mat_matter (id)
);
CREATE INDEX ix_mat_status_history ON mat_status_history (matter_id, changed_at);

-- Every stage / sub-status change (FR-014) must be an active transition in
-- cfg_status_transition (state = sub-status if set, else stage), needs a reason
-- (@app_change_reason) and a signed-in user, and writes its history row here.
-- The lead is changed only through mat_team_member (triggers below).
DELIMITER $$
CREATE TRIGGER mat_matter_guard BEFORE UPDATE ON mat_matter FOR EACH ROW
BEGIN
  DECLARE v_from, v_to VARCHAR(64);
  IF NOT (NEW.stage <=> OLD.stage AND NEW.sub_status <=> OLD.sub_status) THEN
    SET v_from = COALESCE(OLD.sub_status, OLD.stage), v_to = COALESCE(NEW.sub_status, NEW.stage);
    IF v_from <> v_to AND NOT EXISTS (SELECT 1 FROM cfg_status_transition t
                                      WHERE t.workflow_code = 'matter' AND t.status = 'active'
                                        AND t.from_status = v_from AND t.to_status = v_to) THEN
      SET @sys_msg = CONCAT('The matter workflow does not allow ', v_from, ' → ', v_to);
      SIGNAL SQLSTATE '55000' SET MESSAGE_TEXT = @sys_msg;
    END IF;
    IF COALESCE(TRIM(@app_change_reason), '') = '' THEN
      SIGNAL SQLSTATE '22023' SET MESSAGE_TEXT = 'Give a reason for the status change (@app_change_reason)';
    END IF;
    IF @app_user_id IS NULL THEN
      SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'A status change needs the signed-in user (@app_user_id)';
    END IF;
    IF OLD.stage IN ('completed', 'closed', 'cancelled') AND NEW.stage NOT IN ('completed', 'closed', 'cancelled') THEN
      SET NEW.reopened_count = OLD.reopened_count + 1;
    END IF;
  END IF;
  IF NOT (NEW.lead_user_id <=> OLD.lead_user_id) AND COALESCE(@sys_lead_sync, 0) <> 1 THEN
    SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = 'The lead is changed through the matter team (mat_team_member)';
  END IF;
END$$
CREATE TRIGGER mat_matter_history AFTER UPDATE ON mat_matter FOR EACH ROW
BEGIN
  IF NOT (NEW.stage <=> OLD.stage AND NEW.sub_status <=> OLD.sub_status) THEN
    INSERT INTO mat_status_history (matter_id, from_stage, from_sub, to_stage, to_sub, reason, changed_by)
    VALUES (NEW.id, OLD.stage, OLD.sub_status, NEW.stage, NEW.sub_status, TRIM(@app_change_reason), @app_user_id);
  END IF;
END$$
DELIMITER ;
CREATE TRIGGER mat_status_history_no_update BEFORE UPDATE ON mat_status_history FOR EACH ROW CALL sys_append_only('mat_status_history');
CREATE TRIGGER mat_status_history_no_delete BEFORE DELETE ON mat_status_history FOR EACH ROW CALL sys_append_only('mat_status_history');

-- Parties: client, counterparty / opposing party, other (FAQ Q23).
CREATE TABLE mat_party (
  id           BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id    BINARY(16)   NOT NULL,
  party_role   VARCHAR(255) NOT NULL,                       -- cfg_code 'party_role'
  client_id    BINARY(16),                                       -- → crm_client (soft) when the party is a client (conflict checks later)
  name         VARCHAR(300) NOT NULL,
  details      JSON         NOT NULL DEFAULT (JSON_OBJECT()),          -- counsel, address, registration
  relationship VARCHAR(255),
  created_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by   BINARY(16),
  removed_at   DATETIME(6),
  removed_by   BINARY(16),
  FOREIGN KEY (matter_id) REFERENCES mat_matter (id)
);
CREATE INDEX ix_mat_party_matter ON mat_party (matter_id);
CREATE FULLTEXT INDEX ft_mat_party_name ON mat_party (name);   -- future conflict check (TD-14)

-- Team and involvement history (FR-021, FR-056, FR-059). Never updated except
-- to end a period; a role change ends one row and starts another.
CREATE TABLE mat_team_member (
  id                BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id         BINARY(16)    NOT NULL,
  user_id           BINARY(16)    NOT NULL,                  -- → iam_user (soft)
  role              VARCHAR(64)   NOT NULL CHECK (role IN ('lead', 'support', 'external_specialist')),
  started_at        DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  ended_at          DATETIME(6),
  assignment_reason VARCHAR(1000) NOT NULL,                  -- auto text at intake: "AI suggested …" / "added by you"
  reason_source     VARCHAR(255)  NOT NULL CHECK (reason_source IN ('intake_ai_suggested', 'intake_added', 'assign',
                                                                  'reassign', 'rebalance', 'deactivation')),
  recommendation_id BINARY(16),                                  -- → ai_recommendation (soft)
  assigned_by       BINARY(16)    NOT NULL,
  ended_by          BINARY(16),
  end_reason        VARCHAR(1000),
  active_key        TINYINT       AS (IF(ended_at IS NULL, 1, NULL)) VIRTUAL,
  lead_key          TINYINT       AS (IF(role = 'lead' AND ended_at IS NULL, 1, NULL)) VIRTUAL,
  CHECK (ended_at IS NULL OR (ended_at >= started_at AND end_reason IS NOT NULL)),
  FOREIGN KEY (matter_id) REFERENCES mat_matter (id)
);
CREATE UNIQUE INDEX ux_mat_team_one_lead ON mat_team_member (matter_id, lead_key);            -- one active Lead
CREATE UNIQUE INDEX ux_mat_team_active   ON mat_team_member (matter_id, user_id, active_key);  -- one open period per person
CREATE INDEX ix_mat_team_user ON mat_team_member (user_id);
CREATE TRIGGER mat_team_member_no_delete BEFORE DELETE ON mat_team_member FOR EACH ROW CALL sys_forbid_delete('mat_team_member');

-- Keep mat_matter.lead_user_id equal to the active Lead (one owner of the fact).
DELIMITER $$
CREATE TRIGGER mat_team_member_lead_ins AFTER INSERT ON mat_team_member FOR EACH ROW
BEGIN
  IF NEW.role = 'lead' AND NEW.ended_at IS NULL THEN
    SET @sys_lead_sync = 1;
    UPDATE mat_matter SET lead_user_id = NEW.user_id WHERE id = NEW.matter_id;
    SET @sys_lead_sync = NULL;
  END IF;
END$$
CREATE TRIGGER mat_team_member_lead_upd AFTER UPDATE ON mat_team_member FOR EACH ROW
BEGIN
  SET @sys_lead_sync = 1;
  IF OLD.role = 'lead' AND OLD.ended_at IS NULL AND NOT (NEW.role = 'lead' AND NEW.ended_at IS NULL) THEN
    UPDATE mat_matter SET lead_user_id = NULL WHERE id = OLD.matter_id AND lead_user_id <=> OLD.user_id;
  END IF;
  IF NEW.role = 'lead' AND NEW.ended_at IS NULL THEN
    UPDATE mat_matter SET lead_user_id = NEW.user_id WHERE id = NEW.matter_id;
  END IF;
  SET @sys_lead_sync = NULL;
END$$
DELIMITER ;

-- Key dates (FR-012, FR-117: key date changes are audited).
CREATE TABLE mat_key_date (
  id          BINARY(16)  PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  matter_id   BINARY(16)  NOT NULL,
  date_type   VARCHAR(64) NOT NULL,                        -- 'limitation', 'filing', 'reply_due', 'key_date'
  date_value  DATE        NOT NULL,
  note        TEXT,
  created_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16),
  updated_at  DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16),
  row_version INTEGER     NOT NULL DEFAULT 1,
  archived_at DATETIME(6),
  FOREIGN KEY (matter_id) REFERENCES mat_matter (id)
);
CREATE INDEX ix_mat_key_date ON mat_key_date (matter_id, date_value);
CREATE INDEX ix_mat_key_date_upcoming ON mat_key_date (date_value);
