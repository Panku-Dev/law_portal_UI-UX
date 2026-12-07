-- =============================================================================
-- FIRM SCHEMA · 90 · OPTIONAL cross-module foreign keys
-- While every module lives in the same firm schema (MVP), the team MAY switch
-- on these guards for extra integrity. Drop them before moving a module to its
-- own database / service. NOT VALID = no full-table scan when added; run
-- VALIDATE CONSTRAINT later in a quiet window.
-- Decision owner: system architect (see DATABASE_DESIGN.md §5.3, ADR-04).
-- =============================================================================

ALTER TABLE mat_matter      ADD CONSTRAINT fkx_matter_client      FOREIGN KEY (client_id)        REFERENCES crm_client (id)        NOT VALID;
ALTER TABLE mat_matter      ADD CONSTRAINT fkx_matter_type        FOREIGN KEY (matter_type_id)   REFERENCES cfg_matter_type (id)   NOT VALID;
ALTER TABLE mat_matter      ADD CONSTRAINT fkx_matter_practice    FOREIGN KEY (practice_area_id) REFERENCES cfg_practice_area (id) NOT VALID;
ALTER TABLE mat_team_member ADD CONSTRAINT fkx_team_user          FOREIGN KEY (user_id)          REFERENCES iam_user (id)          NOT VALID;
ALTER TABLE tsk_task        ADD CONSTRAINT fkx_task_matter        FOREIGN KEY (matter_id)        REFERENCES mat_matter (id)        NOT VALID;
ALTER TABLE tsk_task        ADD CONSTRAINT fkx_task_owner         FOREIGN KEY (owner_id)         REFERENCES iam_user (id)          NOT VALID;
ALTER TABLE doc_requirement ADD CONSTRAINT fkx_docreq_matter      FOREIGN KEY (matter_id)        REFERENCES mat_matter (id)        NOT VALID;
ALTER TABLE cmp_obligation  ADD CONSTRAINT fkx_obligation_client  FOREIGN KEY (client_id)        REFERENCES crm_client (id)        NOT VALID;
ALTER TABLE ptl_membership  ADD CONSTRAINT fkx_membership_user    FOREIGN KEY (user_id)          REFERENCES iam_user (id)          NOT VALID;
ALTER TABLE ptl_membership  ADD CONSTRAINT fkx_membership_client  FOREIGN KEY (client_id)        REFERENCES crm_client (id)        NOT VALID;

-- Later, per constraint, in a quiet window:
-- ALTER TABLE mat_matter VALIDATE CONSTRAINT fkx_matter_client;
