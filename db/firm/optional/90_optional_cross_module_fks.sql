-- =============================================================================
-- FIRM DATABASE · optional/90 · OPTIONAL cross-module foreign keys (not applied by default)
-- While every module lives in the same firm database (MVP), the team MAY switch
-- on these guards for extra integrity. Drop them before moving a module to its
-- own database / service. foreign_key_checks = 0 adds them without scanning
-- existing rows (MySQL's equivalent of NOT VALID): run SELECT * FROM
-- sys_orphan_check first and fix anything it lists. New rows are checked.
-- Decision owner: system architect (see DATABASE_DESIGN.md §5.3, ADR-04).
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

SET foreign_key_checks = 0;

ALTER TABLE mat_matter      ADD CONSTRAINT fkx_matter_client      FOREIGN KEY (client_id)        REFERENCES crm_client (id);
ALTER TABLE mat_matter      ADD CONSTRAINT fkx_matter_type        FOREIGN KEY (matter_type_id)   REFERENCES cfg_matter_type (id);
ALTER TABLE mat_matter      ADD CONSTRAINT fkx_matter_practice    FOREIGN KEY (practice_area_id) REFERENCES cfg_practice_area (id);
ALTER TABLE mat_team_member ADD CONSTRAINT fkx_team_user          FOREIGN KEY (user_id)          REFERENCES iam_user (id);
ALTER TABLE tsk_task        ADD CONSTRAINT fkx_task_matter        FOREIGN KEY (matter_id)        REFERENCES mat_matter (id);
ALTER TABLE tsk_task        ADD CONSTRAINT fkx_task_owner         FOREIGN KEY (owner_id)         REFERENCES iam_user (id);
ALTER TABLE doc_requirement ADD CONSTRAINT fkx_docreq_matter      FOREIGN KEY (matter_id)        REFERENCES mat_matter (id);
ALTER TABLE cmp_obligation  ADD CONSTRAINT fkx_obligation_client  FOREIGN KEY (client_id)        REFERENCES crm_client (id);
ALTER TABLE ptl_membership  ADD CONSTRAINT fkx_membership_user    FOREIGN KEY (user_id)          REFERENCES iam_user (id);
ALTER TABLE ptl_membership  ADD CONSTRAINT fkx_membership_client  FOREIGN KEY (client_id)        REFERENCES crm_client (id);

SET foreign_key_checks = 1;
