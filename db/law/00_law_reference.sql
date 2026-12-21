-- =============================================================================
-- LAW REFERENCE · its own database: miaki_law            
-- -----------------------------------------------------------------------------
-- Public law text only (Acts of Bangladesh, versions, amendment references).
-- It NEVER holds firm or client content: no matters, requests, suggestions, users.
-- Written by the Law Manager (Miaki admins) only. Firms read it through a read-only
-- login that can see published versions and nothing pending.
-- Conventions as in db/control and db/firm: MySQL 8.4 LTS, InnoDB, utf8mb4_0900_ai_ci,
-- BINARY(16) UUIDv7 ids, DATETIME(6) in UTC, row_version bumped by the application,
-- append-only tables guarded by triggers. Staff ids refer to miaki_control staff (no cross-DB FK).
-- Apply with: mysql miaki_law < law_reference_schema.sql   (database created by the apply script)
-- =============================================================================

SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci;

DELIMITER $$
CREATE PROCEDURE law_append_only(IN p_table VARCHAR(64))
  SQL SECURITY DEFINER
BEGIN
  SET @law_msg = CONCAT(p_table, ' is append-only');
  SIGNAL SQLSTATE '42501' SET MESSAGE_TEXT = @law_msg;
END$$
DELIMITER ;

-- ---------------------------------------------------------------------------
-- Releases: "law database version N". A firm stores the release number next to every
-- suggestion, so it is always known which law text a suggestion was based on.
-- Publishing or rolling back creates a new release; nothing is ever edited in place.
-- ---------------------------------------------------------------------------
CREATE TABLE law_release (
  release_no    INT           PRIMARY KEY AUTO_INCREMENT,
  label         VARCHAR(100)  NOT NULL,                       -- e.g. "2026-12-20 initial load"
  note          VARCHAR(1000),
  rolled_back_of INT,                                         -- set when this release restores an earlier state
  published_at  DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  published_by  BINARY(16),                                   -- NULL = system (initial load)
  FOREIGN KEY (rolled_back_of) REFERENCES law_release (release_no)
);
CREATE TRIGGER law_release_no_update BEFORE UPDATE ON law_release FOR EACH ROW CALL law_append_only('law_release');
CREATE TRIGGER law_release_no_delete BEFORE DELETE ON law_release FOR EACH ROW CALL law_append_only('law_release');

-- ---------------------------------------------------------------------------
-- Acts. One row per Act, whatever its version. `status` is the legal state of the Act:
--   in_force | repealed   normal records
--   empty                 listed by the source with no content (test entries): kept for the record, never searched
--   unavailable           listed by the source but its pages fail (e.g. Act 96): retried at each refresh
-- ---------------------------------------------------------------------------
CREATE TABLE law_act (
  id                 BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  source             VARCHAR(40)  NOT NULL DEFAULT 'bdlaws',  -- bdlaws.minlaw.gov.bd; a Gazette source can be added later
  source_id          INT          NOT NULL,                   -- the site's own number, act-<id>.html
  title              VARCHAR(500) NOT NULL,
  act_no             VARCHAR(40),                             -- as printed (Roman or Bangla digits)
  year_text          VARCHAR(10),                             -- as printed
  year_num           SMALLINT,                                -- same year as a number, for filters and sorting
  act_label          VARCHAR(200),                            -- e.g. "১৯৯৪ সনের ১৮ নং আইন"
  language           CHAR(2)      NOT NULL CHECK (language IN ('bn', 'en')),
  status             VARCHAR(20)  NOT NULL CHECK (status IN ('in_force', 'repealed', 'empty', 'unavailable')),
  publication_text   VARCHAR(100),                            -- as printed
  published_on       CHAR(10),                                -- the same date as YYYY-MM-DD, for sorting (importer)
  source_url         VARCHAR(500) NOT NULL,
  current_version_id BINARY(16),                              -- the published version firms see; NULL until approved
  created_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  row_version        INTEGER      NOT NULL DEFAULT 1,
  UNIQUE KEY uq_law_act_source (source, source_id),
  KEY ix_law_act_status (status, year_num),
  KEY ix_law_act_year (year_num, source_id),
  KEY ix_law_act_language (language, year_num, source_id)
);
CREATE FULLTEXT INDEX ft_law_act_title ON law_act (title);

-- ---------------------------------------------------------------------------
-- Versions of an Act. A new row only when the law text or its footnotes changed (content_hash).
-- review_status: pending (fetched, waiting for a Miaki admin) -> approved (published in `release_id`)
--                -> retired (replaced by a later version, `retired_release_id`) | rejected.
-- ---------------------------------------------------------------------------
CREATE TABLE law_act_version (
  id                  BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  act_id              BINARY(16)   NOT NULL,
  version_no          INT          NOT NULL,
  content_hash        CHAR(64)     NOT NULL,                  -- of what the source published, not of our cleanup
  retrieved_at        DATETIME(6)  NOT NULL,
  last_checked_at     DATETIME(6)  NOT NULL,
  review_status       VARCHAR(20)  NOT NULL DEFAULT 'pending'
                      CHECK (review_status IN ('pending', 'approved', 'rejected', 'retired')),
  reviewed_by         BINARY(16),
  reviewed_at         DATETIME(6),
  review_note         VARCHAR(1000),
  release_id          INT,                                    -- release in which it went live
  retired_release_id  INT,                                    -- release in which a later version replaced it
  quality_flag        VARCHAR(10)  NOT NULL DEFAULT 'ok' CHECK (quality_flag IN ('ok', 'minor', 'garbled')),
  quality             JSON,                                   -- issue counts, numbering gaps (from quality.py)
  change_summary      JSON,                                   -- sections added / removed / changed against the previous version
  preamble            TEXT,
  raw_ref             VARCHAR(300),                           -- where the saved original page is kept (file or object key)
  raw_sha256          CHAR(64),
  UNIQUE KEY uq_law_version (act_id, version_no),
  KEY ix_law_version_review (review_status, retrieved_at),
  FOREIGN KEY (act_id) REFERENCES law_act (id),
  FOREIGN KEY (release_id) REFERENCES law_release (release_no),
  FOREIGN KEY (retired_release_id) REFERENCES law_release (release_no)
);
ALTER TABLE law_act ADD FOREIGN KEY (current_version_id) REFERENCES law_act_version (id);

-- ---------------------------------------------------------------------------
-- Provisions (sections). The text is stored exactly as the source prints it.
-- `search_text` is a search-only copy (heading + text through quality.normalize_bn); it is never shown as the law.
-- Two tables with the same columns, so a pending version can never be read by a firm:
--   law_provision          published versions only (current and historical) - read by firms, has the FULLTEXT index
--   law_provision_pending  versions waiting for review - Law Manager only
-- Publishing = move the rows in one transaction. `is_current` marks the rows of each Act's live version.
-- ---------------------------------------------------------------------------
CREATE TABLE law_provision (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  act_id          BINARY(16)   NOT NULL,                      -- repeated from the version, so a search needs no join
  act_version_id  BINARY(16)   NOT NULL,
  position        INT          NOT NULL,                      -- order inside the Act
  section_no      VARCHAR(20),                                -- as printed ("73", "১৫ক"); NULL for repealed stubs and schedules
  chapter         VARCHAR(500),
  heading         VARCHAR(1000),
  text            MEDIUMTEXT   NOT NULL,
  search_text     MEDIUMTEXT   NOT NULL,
  status          VARCHAR(12)  NOT NULL CHECK (status IN ('in_force', 'repealed')),
  is_current      TINYINT(1)   NOT NULL DEFAULT 0,
  UNIQUE KEY uq_law_provision_pos (act_version_id, position),
  KEY ix_law_provision_lookup (act_id, is_current, section_no),
  FOREIGN KEY (act_id) REFERENCES law_act (id),
  FOREIGN KEY (act_version_id) REFERENCES law_act_version (id)
);
CREATE FULLTEXT INDEX ft_law_provision ON law_provision (search_text);
-- Words of one or two characters (many Bangla words, e.g. কর) are below innodb_ft_min_token_size, so they are
-- indexed here with a 'qqq' suffix (src/law/search.ts). Filled by MySQL from search_text.
ALTER TABLE law_provision ADD COLUMN short_words MEDIUMTEXT GENERATED ALWAYS AS (
  REGEXP_REPLACE(
    REGEXP_REPLACE(search_text, '[\\p{L}\\p{M}\\p{N}]{3,}|[^\\p{L}\\p{M}\\p{N}]+', ' '),
    '([\\p{L}\\p{M}\\p{N}]+)', '$1qqq')
) STORED;
CREATE FULLTEXT INDEX ft_law_provision_short ON law_provision (short_words);

CREATE TABLE law_provision_pending (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  act_id          BINARY(16)   NOT NULL,
  act_version_id  BINARY(16)   NOT NULL,
  position        INT          NOT NULL,
  section_no      VARCHAR(20),
  chapter         VARCHAR(500),
  heading         VARCHAR(1000),
  text            MEDIUMTEXT   NOT NULL,
  search_text     MEDIUMTEXT   NOT NULL,
  status          VARCHAR(12)  NOT NULL CHECK (status IN ('in_force', 'repealed')),
  UNIQUE KEY uq_law_pending_pos (act_version_id, position),
  FOREIGN KEY (act_id) REFERENCES law_act (id),
  FOREIGN KEY (act_version_id) REFERENCES law_act_version (id)
);

-- ---------------------------------------------------------------------------
-- Footnotes = the amendment history printed on the page, and the Acts they cite (usually the amending Act).
-- ---------------------------------------------------------------------------
CREATE TABLE law_footnote (
  id              BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  act_version_id  BINARY(16)   NOT NULL,
  marker          VARCHAR(10)  NOT NULL,                      -- the number used inside the section text, e.g. "[34]"
  text            TEXT         NOT NULL,
  UNIQUE KEY uq_law_footnote (act_version_id, marker),
  FOREIGN KEY (act_version_id) REFERENCES law_act_version (id)
);
CREATE TABLE law_footnote_act (
  footnote_id     BINARY(16)   NOT NULL,
  cited_source_id INT          NOT NULL,                      -- source_id of the cited Act; may be loaded later, so no FK
  PRIMARY KEY (footnote_id, cited_source_id),
  KEY ix_law_footnote_cited (cited_source_id),
  FOREIGN KEY (footnote_id) REFERENCES law_footnote (id)
);

-- ---------------------------------------------------------------------------
-- Fetch runs and the audit trail of every change. Append-only.
-- ---------------------------------------------------------------------------
CREATE TABLE law_ingest_run (
  id           BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  source       VARCHAR(40)  NOT NULL,
  mode         VARCHAR(20)  NOT NULL CHECK (mode IN ('initial', 'refresh')),
  status       VARCHAR(20)  NOT NULL DEFAULT 'running' CHECK (status IN ('running', 'done', 'failed')),
  started_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  finished_at  DATETIME(6),
  started_by   BINARY(16),                                    -- NULL = scheduled job
  counts       JSON                                           -- new / updated / unchanged / failed
);

CREATE TABLE law_change_log (
  id          BINARY(16)   PRIMARY KEY DEFAULT (UUID_TO_BIN(UUID(), 1)),
  at          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  event       VARCHAR(30)  NOT NULL CHECK (event IN ('ingested', 'approved', 'rejected', 'published', 'rolled_back',
                                                     'marked_unavailable', 'marked_empty')),
  act_id      BINARY(16),
  version_id  BINARY(16),
  release_id  INT,
  run_id      BINARY(16),
  actor       BINARY(16),                                     -- NULL = system
  detail      JSON,
  KEY ix_law_change_act (act_id, at)
);
CREATE TRIGGER law_change_log_no_update BEFORE UPDATE ON law_change_log FOR EACH ROW CALL law_append_only('law_change_log');
CREATE TRIGGER law_change_log_no_delete BEFORE DELETE ON law_change_log FOR EACH ROW CALL law_append_only('law_change_log');

-- ---------------------------------------------------------------------------
-- What firms may read: only published (approved) versions.
-- ---------------------------------------------------------------------------
CREATE VIEW law_v_current_act AS
SELECT a.id, a.source_id, a.title, a.act_no, a.year_text, a.year_num, a.act_label, a.language, a.status,
       a.publication_text, a.source_url, v.id AS version_id, v.version_no, v.release_id,
       v.quality_flag, v.retrieved_at, v.last_checked_at, v.preamble, a.published_on
FROM law_act a
JOIN law_act_version v ON v.id = a.current_version_id AND v.review_status = 'approved';

-- Footnotes of published (current or retired) versions only, so a pending version never leaks.
CREATE VIEW law_v_footnote AS
SELECT f.id, f.act_version_id, f.marker, f.text
FROM law_footnote f
JOIN law_act_version v ON v.id = f.act_version_id AND v.review_status IN ('approved', 'retired');

-- ---------------------------------------------------------------------------
-- Logins (grants only; the apply script creates the accounts, as for miaki_control).
--   miaki_law_reader  firm API: SELECT on published data only. Cannot see pending rows or versions in review.
--   miaki_law_admin   Law Manager: SELECT, INSERT, UPDATE; DELETE only on law_provision_pending (clearing a rejected fetch);
--                     INSERT only (no UPDATE/DELETE) on the append-only tables; no DDL.
-- ---------------------------------------------------------------------------
CREATE ROLE IF NOT EXISTS 'miaki_law_reader', 'miaki_law_admin';
GRANT SELECT ON law_v_current_act      TO 'miaki_law_reader';
GRANT SELECT ON law_provision          TO 'miaki_law_reader';
GRANT SELECT ON law_v_footnote         TO 'miaki_law_reader';
GRANT SELECT ON law_footnote_act       TO 'miaki_law_reader';
GRANT SELECT ON law_release            TO 'miaki_law_reader';

GRANT SELECT, INSERT, UPDATE ON law_act                TO 'miaki_law_admin';
GRANT SELECT, INSERT, UPDATE ON law_act_version        TO 'miaki_law_admin';
GRANT SELECT, INSERT, UPDATE ON law_provision          TO 'miaki_law_admin';
GRANT SELECT, INSERT, UPDATE ON law_provision_pending  TO 'miaki_law_admin';
GRANT SELECT, INSERT, UPDATE ON law_footnote           TO 'miaki_law_admin';
GRANT SELECT, INSERT, UPDATE ON law_footnote_act       TO 'miaki_law_admin';
GRANT SELECT, INSERT, UPDATE ON law_ingest_run         TO 'miaki_law_admin';
GRANT DELETE                 ON law_provision_pending  TO 'miaki_law_admin';
GRANT SELECT, INSERT         ON law_release            TO 'miaki_law_admin';
GRANT SELECT, INSERT         ON law_change_log         TO 'miaki_law_admin';
GRANT SELECT                 ON law_v_current_act      TO 'miaki_law_admin';
GRANT SELECT                 ON law_v_footnote         TO 'miaki_law_admin';
