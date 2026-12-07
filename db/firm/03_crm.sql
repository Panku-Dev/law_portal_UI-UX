-- =============================================================================
-- FIRM DATABASE · 03 · Client 360° and legal CRM (module M1)
-- Requirements: FR-001..003, FR-081, FR-097..099, DATA-005, FAQ Q22..Q27, Q135..136.
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE TABLE crm_client (
  id                      BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  client_no               VARCHAR(64)   NOT NULL UNIQUE,     -- CL-0412, never changes (FR-001)
  client_kind             VARCHAR(64)   NOT NULL DEFAULT 'organisation' CHECK (client_kind IN ('person', 'organisation')),
  legal_name              VARCHAR(300)  NOT NULL,
  display_name            VARCHAR(300)  NOT NULL,
  status                  VARCHAR(64)   NOT NULL DEFAULT 'active'
                          CHECK (status IN ('prospect', 'active', 'inactive', 'archived')),
  client_type             VARCHAR(64),                            -- cfg_code 'client_type'
  industry                VARCHAR(64),                            -- cfg_code 'industry'
  registration_no         VARCHAR(64),
  tax_id                  VARCHAR(255),
  phone                   VARCHAR(40),
  email                   VARCHAR(320),
  address                 JSON,                           -- {"line1":..,"city":..,"country":"BD"}
  relationship_partner_id BINARY(16),                            -- → iam_user (soft). SRS relationship_owner
  primary_contact_id      BINARY(16),                            -- → crm_contact
  legacy_refs             JSON          NOT NULL DEFAULT (JSON_ARRAY()), -- migrated ids (FAQ Q136)
  attrs                   JSON          NOT NULL DEFAULT (JSON_OBJECT()), -- custom fields (cfg_field_def)
  legal_hold              BOOLEAN       NOT NULL DEFAULT false,
  created_at              DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by              BINARY(16),
  updated_at              DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by              BINARY(16),
  row_version             INTEGER       NOT NULL DEFAULT 1,
  archived_at             DATETIME(6),
  archived_by             BINARY(16),
  archive_reason          VARCHAR(1000)
);
CREATE INDEX ix_crm_client_partner ON crm_client (relationship_partner_id);
CREATE FULLTEXT INDEX ft_crm_client ON crm_client (display_name, legal_name, client_no, registration_no);
-- Duplicate check (FR-007): MATCH ... AGAINST on ft_crm_client plus exact registration_no /
-- email / phone matches; fuzzy name similarity is scored in the application.
CREATE INDEX ix_crm_client_regno   ON crm_client (registration_no);
CREATE TRIGGER crm_client_no_delete BEFORE DELETE ON crm_client FOR EACH ROW CALL sys_forbid_delete('crm_client');

-- Related entities: parent, subsidiary, sister concern / group (FAQ Q25).
CREATE TABLE crm_client_relation (
  id                BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  client_id         BINARY(16)   NOT NULL,
  related_client_id BINARY(16),
  related_name      VARCHAR(300),                                  -- when the related entity is not a client
  relation_type     VARCHAR(64)  NOT NULL,                  -- cfg_code 'relationship_type'
  note              TEXT,
  created_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16),
  ended_at          DATETIME(6),
  CHECK (related_client_id IS NOT NULL OR related_name IS NOT NULL),
  CHECK (NOT (related_client_id <=> client_id)),
  FOREIGN KEY (client_id) REFERENCES crm_client (id),
  FOREIGN KEY (related_client_id) REFERENCES crm_client (id)
);
CREATE INDEX ix_crm_relation_client  ON crm_client_relation (client_id);
CREATE INDEX ix_crm_relation_related ON crm_client_relation (related_client_id);

-- Contacts. A person who is a contact at two organisations has two rows that
-- share user_id (portal "Switch organisation"). Removing = Inactive, history kept.
CREATE TABLE crm_contact (
  id              BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  client_id       BINARY(16)    NOT NULL,
  full_name       VARCHAR(300)  NOT NULL,
  designation     VARCHAR(300),
  department      VARCHAR(255),
  email           VARCHAR(320),
  phone           VARCHAR(40),
  is_primary      BOOLEAN       NOT NULL DEFAULT false,
  user_id         BINARY(16),                                    -- → iam_user (soft) when the contact has portal access
  status          VARCHAR(64)   NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  inactive_reason VARCHAR(1000),
  attrs           JSON          NOT NULL DEFAULT (JSON_OBJECT()),
  created_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by      BINARY(16),
  updated_at      DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by      BINARY(16),
  row_version     INTEGER       NOT NULL DEFAULT 1,
  primary_key     TINYINT       AS (IF(is_primary AND status = 'active', 1, NULL)) VIRTUAL,
  CHECK (status = 'active' OR inactive_reason IS NOT NULL),
  FOREIGN KEY (client_id) REFERENCES crm_client (id)
);
CREATE INDEX ix_crm_contact_client ON crm_contact (client_id);
CREATE INDEX ix_crm_contact_user   ON crm_contact (user_id);
CREATE INDEX ix_crm_contact_email  ON crm_contact (email);
CREATE UNIQUE INDEX ux_crm_contact_primary ON crm_contact (client_id, primary_key);   -- one active primary contact
CREATE TRIGGER crm_contact_no_delete BEFORE DELETE ON crm_contact FOR EACH ROW CALL sys_forbid_delete('crm_contact');

ALTER TABLE crm_client
  ADD CONSTRAINT fk_crm_client_primary_contact FOREIGN KEY (primary_contact_id) REFERENCES crm_contact (id);

-- Interactions: meeting, call, pasted email, portal interaction (FR-003, FAQ Q26).
CREATE TABLE crm_interaction (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  client_id        BINARY(16)    NOT NULL,
  matter_id        BINARY(16),                                   -- → mat_matter (soft), optional
  interaction_type VARCHAR(64)   NOT NULL,                   -- cfg_code 'interaction_type'
  direction        VARCHAR(64)   CHECK (direction IN ('inbound', 'outbound', 'internal')),
  occurred_at      DATETIME(6)   NOT NULL,
  summary          TEXT          NOT NULL,
  visibility       VARCHAR(64)   NOT NULL DEFAULT 'team' CHECK (visibility IN ('team', 'partner_only', 'client_visible')),
  source_ref       JSON,                                  -- pasted email headers, document ids
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  archived_at      DATETIME(6),
  archived_by      BINARY(16),
  archive_reason   VARCHAR(1000),
  FOREIGN KEY (client_id) REFERENCES crm_client (id)
);
CREATE INDEX ix_crm_interaction_client ON crm_interaction (client_id, occurred_at DESC);
CREATE INDEX ix_crm_interaction_matter ON crm_interaction (matter_id);
CREATE TRIGGER crm_interaction_no_delete BEFORE DELETE ON crm_interaction FOR EACH ROW CALL sys_forbid_delete('crm_interaction');

CREATE TABLE crm_interaction_participant (
  interaction_id   BINARY(16)   NOT NULL,
  participant_type VARCHAR(64)  NOT NULL CHECK (participant_type IN ('user', 'contact', 'external')),
  participant_id   BINARY(16),
  display_name     VARCHAR(300) NOT NULL,
  PRIMARY KEY (interaction_id, participant_type, display_name),
  FOREIGN KEY (interaction_id) REFERENCES crm_interaction (id)
);

-- Proactive service opportunities for the relationship partner (FR-081, FR-099).
CREATE TABLE crm_opportunity (
  id               BINARY(16)    PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  client_id        BINARY(16)    NOT NULL,
  source_type      VARCHAR(64)   NOT NULL CHECK (source_type IN ('obligation', 'matter', 'ai', 'manual')),
  source_id        BINARY(16),
  title            VARCHAR(300)  NOT NULL,
  description      TEXT,
  owner_id         BINARY(16)    NOT NULL,                   -- relationship partner
  status           VARCHAR(64)   NOT NULL DEFAULT 'open'
                   CHECK (status IN ('open', 'follow_up', 'converted', 'dismissed')),
  follow_up_due    DATE,
  follow_up_task   BINARY(16),                                   -- → tsk_task (soft)
  dismissed_reason VARCHAR(1000),
  created_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by       BINARY(16),
  updated_at       DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by       BINARY(16),
  row_version      INTEGER       NOT NULL DEFAULT 1,
  CHECK (status <> 'dismissed' OR dismissed_reason IS NOT NULL),
  CHECK (status <> 'follow_up' OR follow_up_due IS NOT NULL),
  FOREIGN KEY (client_id) REFERENCES crm_client (id)
);
CREATE INDEX ix_crm_opp_owner ON crm_opportunity (owner_id, status);
CREATE INDEX ix_crm_opp_client ON crm_opportunity (client_id);
CREATE TRIGGER crm_opportunity_no_delete BEFORE DELETE ON crm_opportunity FOR EACH ROW CALL sys_forbid_delete('crm_opportunity');
