-- liquibase formatted sql
-- The script update_db_extend_rating-4.0.2-4.1.0.sql named below was renamed update_db_extend_rating-4.1.0-4.1.1.sql (its text here counts in the checksums), so a site already at 4.1.0 runs it too, when it goes to 4.1.1.

--
-- Pre-execution script of the module (plugin-liquibase >= 2.0.2), run before the version resolution of the main
-- liquibase update.
--
-- The SQL files of the 3.x releases carry no Liquibase header: on a Lutece 7 site, plugin-liquibase records no
-- version for extend-rating. Without one, the main run takes the module for a fresh install: init_core fails on the
-- existing rights and create_db drops extend_rating and extend_rating_config with every vote and configuration.
-- Each changeset records the version the existing schema proves, when the tables exist and no version does:
--   - extend_rating_vote_type present: a 1.1.5 to 2.x schema, the 2.0.0 to 3.0.0 upgrade still has to run;
--   - extend_rating_vote_type absent: the 3.x schema, unchanged since 3.0.0.
-- False on a fresh install and on a site already followed by Liquibase (MARK_RAN; the query itself may fail on an
-- empty database: onError:MARK_RAN). Each statement repeats its condition, for a run that ignores preconditions.
--

-- changeset extend-rating:prerun-version-of-a-v7-site-2.0.0
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM core_datastore WHERE entity_key LIKE '%core.plugins.status.extend-rating.version'
-- precondition-sql-check expectedResult:2 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name IN ('extend_rating_config', 'extend_rating_vote_type')
INSERT INTO core_datastore (entity_key, entity_value)
SELECT 'core.plugins.status.extend-rating.version', '2.0.0' FROM information_schema.tables
WHERE table_schema = database() AND table_name = 'extend_rating_vote_type'
AND EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_config')
AND NOT EXISTS (SELECT 1 FROM core_datastore WHERE entity_key LIKE '%core.plugins.status.extend-rating.version');

-- changeset extend-rating:prerun-version-of-a-v7-site-3.0.0
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM core_datastore WHERE entity_key LIKE '%core.plugins.status.extend-rating.version'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_config'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_vote_type'
INSERT INTO core_datastore (entity_key, entity_value)
SELECT 'core.plugins.status.extend-rating.version', '3.0.0' FROM information_schema.tables
WHERE table_schema = database() AND table_name = 'extend_rating_config'
AND NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_vote_type')
AND NOT EXISTS (SELECT 1 FROM core_datastore WHERE entity_key LIKE '%core.plugins.status.extend-rating.version');

-- changeset extend-rating:prerun-rating-votes-from-totals dbms:mariadb,mysql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = database() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = database() AND table_name = 'extend_rating' AND column_name = 'score_positifs_votes'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_vote_history'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_v3'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM extend_rating WHERE vote_count >= 100000
-- comment: extend_rating still holds the 2.x totals although the vote history is gone: the 2.0.0 to 3.0.0 upgrade
-- ran before its votes were kept (fixed in update_db_extend_rating-2.0.0-3.0.0.sql). Same rebuilding as
-- update_db_extend_rating-4.0.2-4.1.0.sql, here for a site whose recorded version is already 4.1.0 (4.1.0-beta-01,
-- the qualifier being ignored), which never runs that script. A 2.x site that still has its history is left to the
-- upgrade scripts, which copy it first. More than 99999 votes on a resource: left as it is (see the 4.1.0 script).
CREATE TABLE extend_rating_v3 (
	id_rating INT AUTO_INCREMENT,
	id_extender_history INT DEFAULT 0 NOT NULL,
	id_resource VARCHAR(100) DEFAULT '' NOT NULL,
	resource_type VARCHAR(255) DEFAULT '' NOT NULL,
	user_guid VARCHAR(255) DEFAULT '' NOT NULL,
	rating_value float NOT NULL,
	rating_type VARCHAR(100) NOT NULL,
	PRIMARY KEY (id_rating)
);
DROP TABLE IF EXISTS extend_rating_tmp_digits;
CREATE TABLE extend_rating_tmp_digits (d INT NOT NULL);
INSERT INTO extend_rating_tmp_digits (d) VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9);
INSERT INTO extend_rating_v3 (rating_type, id_extender_history, id_resource, resource_type, user_guid, rating_value)
SELECT r.rating_type, 0, r.id_resource, r.resource_type, '',
       CASE WHEN r.rating_type = 'fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' THEN CASE WHEN n.n < r.likes THEN 1 ELSE -1 END
            ELSE r.missing_sum / r.missing_count END
FROM ( SELECT a.id_resource, a.resource_type, a.rating_type, a.missing_count, a.missing_sum,
              LEAST(GREATEST(ROUND((a.missing_count + a.missing_sum) / 2), 0), a.missing_count) AS likes
       FROM ( SELECT o.id_resource, o.resource_type,
                     CASE COALESCE( (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND x.id_resource = o.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND '*' = x.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_rating_config c WHERE c.id_extender = -1), '3' ) WHEN '1' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.StarRating' WHEN '2' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' WHEN '3' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.SimpleRating' ELSE COALESCE( (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND x.id_resource = o.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND '*' = x.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_rating_config c WHERE c.id_extender = -1), '3' ) END AS rating_type,
                     o.vote_count - (SELECT COUNT(*) FROM extend_rating_v3 h WHERE h.id_resource = o.id_resource AND LOWER(h.resource_type) = LOWER(o.resource_type)) AS missing_count,
                     o.score_value - (SELECT COALESCE(SUM(h.rating_value), 0) FROM extend_rating_v3 h WHERE h.id_resource = o.id_resource AND LOWER(h.resource_type) = LOWER(o.resource_type)) AS missing_sum
              FROM extend_rating o ) a
       WHERE a.missing_count > 0 ) r
JOIN ( SELECT d1.d + 10 * d2.d + 100 * d3.d + 1000 * d4.d + 10000 * d5.d AS n FROM extend_rating_tmp_digits d1 CROSS JOIN extend_rating_tmp_digits d2 CROSS JOIN extend_rating_tmp_digits d3 CROSS JOIN extend_rating_tmp_digits d4 CROSS JOIN extend_rating_tmp_digits d5 ) n ON n.n < r.missing_count;
DROP TABLE extend_rating_tmp_digits;
RENAME TABLE extend_rating TO extend_rating_v1_backup, extend_rating_v3 TO extend_rating;

-- changeset extend-rating:prerun-rating-votes-from-totals-postgresql dbms:postgresql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'extend_rating' AND column_name = 'score_positifs_votes'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_vote_history'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_v3'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM extend_rating WHERE vote_count >= 100000
-- comment: extend_rating still holds the 2.x totals although the vote history is gone: the 2.0.0 to 3.0.0 upgrade
-- ran before its votes were kept (fixed in update_db_extend_rating-2.0.0-3.0.0.sql). Same rebuilding as
-- update_db_extend_rating-4.0.2-4.1.0.sql, here for a site whose recorded version is already 4.1.0 (4.1.0-beta-01,
-- the qualifier being ignored), which never runs that script. A 2.x site that still has its history is left to the
-- upgrade scripts, which copy it first. More than 99999 votes on a resource: left as it is (see the 4.1.0 script).
CREATE TABLE extend_rating_v3 (
	id_rating SERIAL,
	id_extender_history INT DEFAULT 0 NOT NULL,
	id_resource VARCHAR(100) DEFAULT '' NOT NULL,
	resource_type VARCHAR(255) DEFAULT '' NOT NULL,
	user_guid VARCHAR(255) DEFAULT '' NOT NULL,
	rating_value float NOT NULL,
	rating_type VARCHAR(100) NOT NULL,
	PRIMARY KEY (id_rating)
);
DROP TABLE IF EXISTS extend_rating_tmp_digits;
CREATE TABLE extend_rating_tmp_digits (d INT NOT NULL);
INSERT INTO extend_rating_tmp_digits (d) VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9);
INSERT INTO extend_rating_v3 (rating_type, id_extender_history, id_resource, resource_type, user_guid, rating_value)
SELECT r.rating_type, 0, r.id_resource, r.resource_type, '',
       CASE WHEN r.rating_type = 'fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' THEN CASE WHEN n.n < r.likes THEN 1 ELSE -1 END
            ELSE r.missing_sum / r.missing_count END
FROM ( SELECT a.id_resource, a.resource_type, a.rating_type, a.missing_count, a.missing_sum,
              LEAST(GREATEST(ROUND((a.missing_count + a.missing_sum) / 2), 0), a.missing_count) AS likes
       FROM ( SELECT o.id_resource, o.resource_type,
                     CASE COALESCE( (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND x.id_resource = o.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND '*' = x.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_rating_config c WHERE c.id_extender = -1), '3' ) WHEN '1' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.StarRating' WHEN '2' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' WHEN '3' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.SimpleRating' ELSE COALESCE( (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND x.id_resource = o.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(o.resource_type) AND '*' = x.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_rating_config c WHERE c.id_extender = -1), '3' ) END AS rating_type,
                     o.vote_count - (SELECT COUNT(*) FROM extend_rating_v3 h WHERE h.id_resource = o.id_resource AND LOWER(h.resource_type) = LOWER(o.resource_type)) AS missing_count,
                     o.score_value - (SELECT COALESCE(SUM(h.rating_value), 0) FROM extend_rating_v3 h WHERE h.id_resource = o.id_resource AND LOWER(h.resource_type) = LOWER(o.resource_type)) AS missing_sum
              FROM extend_rating o ) a
       WHERE a.missing_count > 0 ) r
JOIN ( SELECT d1.d + 10 * d2.d + 100 * d3.d + 1000 * d4.d + 10000 * d5.d AS n FROM extend_rating_tmp_digits d1 CROSS JOIN extend_rating_tmp_digits d2 CROSS JOIN extend_rating_tmp_digits d3 CROSS JOIN extend_rating_tmp_digits d4 CROSS JOIN extend_rating_tmp_digits d5 ) n ON n.n < r.missing_count;
DROP TABLE extend_rating_tmp_digits;
ALTER TABLE extend_rating RENAME TO extend_rating_v1_backup;
ALTER TABLE extend_rating_v3 RENAME TO extend_rating;

-- changeset extend-rating:prerun-rating-names-postgresql dbms:postgresql splitStatements:false
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_v1_backup'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM pg_constraint WHERE conname = 'extend_rating_v3_pkey'
-- comment: the renamed tables keep the names of their primary key and sequence; they get the names of a fresh install.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'extend_rating_pkey' AND conrelid = 'extend_rating_v1_backup'::regclass) THEN
        ALTER TABLE extend_rating_v1_backup RENAME CONSTRAINT extend_rating_pkey TO extend_rating_v1_backup_pkey;
    END IF;
    IF EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'extend_rating_v3_pkey') THEN
        ALTER TABLE extend_rating RENAME CONSTRAINT extend_rating_v3_pkey TO extend_rating_pkey;
    END IF;
    IF to_regclass('extend_rating_id_rating_seq') IS NULL AND to_regclass('extend_rating_v3_id_rating_seq') IS NOT NULL THEN
        ALTER SEQUENCE extend_rating_v3_id_rating_seq RENAME TO extend_rating_id_rating_seq;
    END IF;
END $$;
