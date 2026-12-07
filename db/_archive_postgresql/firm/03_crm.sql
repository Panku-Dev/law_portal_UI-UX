-- =============================================================================
-- FIRM SCHEMA · 03 · Client 360° and legal CRM (module M1)
-- Requirements: FR-001..003, FR-081, FR-097..099, DATA-005, FAQ Q22..Q27, Q135..136.
-- =============================================================================

CREATE TABLE crm_client (
  id                      uuid        PRIMARY KEY DEFAULT uuidv7(),
  client_no               text        NOT NULL UNIQUE,     -- CL-0412, never changes (FR-001)
  client_kind             text        NOT NULL DEFAULT 'organisation' CHECK (client_kind IN ('person', 'organisation')),
  legal_name              text        NOT NULL,
  display_name            text        NOT NULL,
  status                  text        NOT NULL DEFAULT 'active'
                          CHECK (status IN ('prospect', 'active', 'inactive', 'archived')),
  client_type             text,                            -- cfg_code 'client_type'
  industry                text,                            -- cfg_code 'industry'
  registration_no         text,
  tax_id                  text,
  phone                   text,
  email                   text,
  address                 jsonb,                           -- {"line1":..,"city":..,"country":"BD"}
  relationship_partner_id uuid,                            -- → iam_user (soft). SRS relationship_owner
  primary_contact_id      uuid,                            -- → crm_contact
  legacy_refs             jsonb       NOT NULL DEFAULT '[]', -- migrated ids (FAQ Q136)
  attrs                   jsonb       NOT NULL DEFAULT '{}', -- custom fields (cfg_field_def)
  search_tsv              tsvector GENERATED ALWAYS AS (
                            to_tsvector('simple', coalesce(display_name, '') || ' ' || coalesce(legal_name, '') || ' ' ||
                                                  coalesce(client_no, '') || ' ' || coalesce(registration_no, ''))) STORED,
  legal_hold              boolean     NOT NULL DEFAULT false,
  created_at              timestamptz NOT NULL DEFAULT now(),
  created_by              uuid,
  updated_at              timestamptz NOT NULL DEFAULT now(),
  updated_by              uuid,
  row_version             integer     NOT NULL DEFAULT 1,
  archived_at             timestamptz,
  archived_by             uuid,
  archive_reason          text
);
CREATE INDEX ix_crm_client_partner ON crm_client (relationship_partner_id) WHERE archived_at IS NULL;
CREATE INDEX ix_crm_client_search  ON crm_client USING gin (search_tsv);
CREATE INDEX ix_crm_client_name_trgm ON crm_client USING gin (lower(legal_name) gin_trgm_ops);  -- duplicate check (FR-007)
CREATE INDEX ix_crm_client_regno   ON crm_client (registration_no) WHERE registration_no IS NOT NULL;
SELECT sys_attach_std_triggers('crm_client');

-- Related entities: parent, subsidiary, sister concern / group (FAQ Q25).
CREATE TABLE crm_client_relation (
  id                uuid        PRIMARY KEY DEFAULT uuidv7(),
  client_id         uuid        NOT NULL REFERENCES crm_client (id),
  related_client_id uuid        REFERENCES crm_client (id),
  related_name      text,                                  -- when the related entity is not a client
  relation_type     text        NOT NULL,                  -- cfg_code 'relationship_type'
  note              text,
  created_at        timestamptz NOT NULL DEFAULT now(),
  created_by        uuid,
  ended_at          timestamptz,
  CHECK (related_client_id IS NOT NULL OR related_name IS NOT NULL),
  CHECK (related_client_id IS DISTINCT FROM client_id)
);
CREATE INDEX ix_crm_relation_client  ON crm_client_relation (client_id);
CREATE INDEX ix_crm_relation_related ON crm_client_relation (related_client_id);

-- Contacts. A person who is a contact at two organisations has two rows that
-- share user_id (portal "Switch organisation"). Removing = Inactive, history kept.
CREATE TABLE crm_contact (
  id              uuid        PRIMARY KEY DEFAULT uuidv7(),
  client_id       uuid        NOT NULL REFERENCES crm_client (id),
  full_name       text        NOT NULL,
  designation     text,
  department      text,
  email           text,
  phone           text,
  is_primary      boolean     NOT NULL DEFAULT false,
  user_id         uuid,                                    -- → iam_user (soft) when the contact has portal access
  status          text        NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'inactive')),
  inactive_reason text,
  attrs           jsonb       NOT NULL DEFAULT '{}',
  created_at      timestamptz NOT NULL DEFAULT now(),
  created_by      uuid,
  updated_at      timestamptz NOT NULL DEFAULT now(),
  updated_by      uuid,
  row_version     integer     NOT NULL DEFAULT 1,
  CHECK (status = 'active' OR inactive_reason IS NOT NULL)
);
CREATE INDEX ix_crm_contact_client ON crm_contact (client_id) WHERE status = 'active';
CREATE INDEX ix_crm_contact_user   ON crm_contact (user_id) WHERE user_id IS NOT NULL;
CREATE INDEX ix_crm_contact_email  ON crm_contact (lower(email));
CREATE UNIQUE INDEX ux_crm_contact_primary ON crm_contact (client_id) WHERE is_primary AND status = 'active';
SELECT sys_attach_std_triggers('crm_contact');

ALTER TABLE crm_client
  ADD CONSTRAINT fk_crm_client_primary_contact FOREIGN KEY (primary_contact_id) REFERENCES crm_contact (id);

-- Interactions: meeting, call, pasted email, portal interaction (FR-003, FAQ Q26).
CREATE TABLE crm_interaction (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  client_id        uuid        NOT NULL REFERENCES crm_client (id),
  matter_id        uuid,                                   -- → mat_matter (soft), optional
  interaction_type text        NOT NULL,                   -- cfg_code 'interaction_type'
  direction        text        CHECK (direction IN ('inbound', 'outbound', 'internal')),
  occurred_at      timestamptz NOT NULL,
  summary          text        NOT NULL,
  visibility       text        NOT NULL DEFAULT 'team' CHECK (visibility IN ('team', 'partner_only', 'client_visible')),
  source_ref       jsonb,                                  -- pasted email headers, document ids
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  archived_at      timestamptz,
  archived_by      uuid,
  archive_reason   text
);
CREATE INDEX ix_crm_interaction_client ON crm_interaction (client_id, occurred_at DESC);
CREATE INDEX ix_crm_interaction_matter ON crm_interaction (matter_id) WHERE matter_id IS NOT NULL;
SELECT sys_attach_std_triggers('crm_interaction');

CREATE TABLE crm_interaction_participant (
  interaction_id   uuid NOT NULL REFERENCES crm_interaction (id),
  participant_type text NOT NULL CHECK (participant_type IN ('user', 'contact', 'external')),
  participant_id   uuid,
  display_name     text NOT NULL,
  PRIMARY KEY (interaction_id, participant_type, display_name)
);

-- Proactive service opportunities for the relationship partner (FR-081, FR-099).
CREATE TABLE crm_opportunity (
  id               uuid        PRIMARY KEY DEFAULT uuidv7(),
  client_id        uuid        NOT NULL REFERENCES crm_client (id),
  source_type      text        NOT NULL CHECK (source_type IN ('obligation', 'matter', 'ai', 'manual')),
  source_id        uuid,
  title            text        NOT NULL,
  description      text,
  owner_id         uuid        NOT NULL,                   -- relationship partner
  status           text        NOT NULL DEFAULT 'open'
                   CHECK (status IN ('open', 'follow_up', 'converted', 'dismissed')),
  follow_up_due    date,
  follow_up_task   uuid,                                   -- → tsk_task (soft)
  dismissed_reason text,
  created_at       timestamptz NOT NULL DEFAULT now(),
  created_by       uuid,
  updated_at       timestamptz NOT NULL DEFAULT now(),
  updated_by       uuid,
  row_version      integer     NOT NULL DEFAULT 1,
  CHECK (status <> 'dismissed' OR dismissed_reason IS NOT NULL),
  CHECK (status <> 'follow_up' OR follow_up_due IS NOT NULL)
);
CREATE INDEX ix_crm_opp_owner ON crm_opportunity (owner_id, status);
CREATE INDEX ix_crm_opp_client ON crm_opportunity (client_id);
SELECT sys_attach_std_triggers('crm_opportunity');
