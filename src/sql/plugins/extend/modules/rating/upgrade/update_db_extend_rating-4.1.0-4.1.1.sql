-- liquibase formatted sql
--
-- Brings a database of the released 4.1.0 to 4.1.1. These changes were first written in update_db_extend_rating-4.0.2-4.1.0.sql, after
-- 4.1.0 was built: a database already at 4.1.0 never runs a script whose target is 4.1.0 or below. The guards mark a change that is
-- already there as ran.
--

-- changeset extend-rating:update_db_extend_rating-4.1.0-4.1.1-rating-v3-table dbms:mariadb,mysql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = database() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_v3'
-- comment formerly update_db_extend_rating-4.0.2-4.1.0-rating-v3-table
-- comment: a site whose extend_rating still holds the 2.x totals although it is past 3.0.0 (that upgrade dropped the
-- vote history without converting the table): the votes are rebuilt from the totals only.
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

-- changeset extend-rating:update_db_extend_rating-4.1.0-4.1.1-rating-votes-limit dbms:mariadb,mysql
-- preconditions onFail:HALT onError:MARK_RAN
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM extend_rating WHERE vote_count >= 100000
-- comment formerly update_db_extend_rating-4.0.2-4.1.0-rating-votes-limit
-- comment: the rebuilding below generates at most 99999 votes per resource; it stops here rather than lose votes.
SELECT 1 FROM extend_rating WHERE 1 = 0;

-- changeset extend-rating:update_db_extend_rating-4.1.0-4.1.1-rating-votes-from-totals dbms:mariadb,mysql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = database() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_v3'
-- comment formerly update_db_extend_rating-4.0.2-4.1.0-rating-votes-from-totals
-- comment: extend_rating_v3 holds the votes copied from the history (none when the history was already gone). The
-- votes a resource counted but its history does not hold are generated, without a user: count and sum of the 2.x
-- totals are kept (thumbs: likes and dislikes from that sum; other types: each missing vote has their mean value).
-- When the history holds more votes than the totals, the history is kept as it is. The 2.x table is renamed to
-- extend_rating_v1_backup, for the site to check and then drop.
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

-- changeset extend-rating:update_db_extend_rating-4.1.0-4.1.1-rating-v3-table-postgresql dbms:postgresql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_v3'
-- comment formerly update_db_extend_rating-4.0.2-4.1.0-rating-v3-table-postgresql
-- comment: a site whose extend_rating still holds the 2.x totals although it is past 3.0.0 (that upgrade dropped the
-- vote history without converting the table): the votes are rebuilt from the totals only.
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

-- changeset extend-rating:update_db_extend_rating-4.1.0-4.1.1-rating-votes-limit-postgresql dbms:postgresql
-- preconditions onFail:HALT onError:MARK_RAN
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM extend_rating WHERE vote_count >= 100000
-- comment formerly update_db_extend_rating-4.0.2-4.1.0-rating-votes-limit-postgresql
-- comment: the rebuilding below generates at most 99999 votes per resource; it stops here rather than lose votes.
SELECT 1 FROM extend_rating WHERE 1 = 0;

-- changeset extend-rating:update_db_extend_rating-4.1.0-4.1.1-rating-votes-from-totals-postgresql dbms:postgresql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_v3'
-- comment formerly update_db_extend_rating-4.0.2-4.1.0-rating-votes-from-totals-postgresql
-- comment: extend_rating_v3 holds the votes copied from the history (none when the history was already gone). The
-- votes a resource counted but its history does not hold are generated, without a user: count and sum of the 2.x
-- totals are kept (thumbs: likes and dislikes from that sum; other types: each missing vote has their mean value).
-- When the history holds more votes than the totals, the history is kept as it is. The 2.x table is renamed to
-- extend_rating_v1_backup, for the site to check and then drop.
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

-- changeset extend-rating:update_db_extend_rating-4.1.0-4.1.1-rating-names-postgresql dbms:postgresql splitStatements:false
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_v1_backup'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM pg_constraint WHERE conname = 'extend_rating_v3_pkey'
-- comment formerly update_db_extend_rating-4.0.2-4.1.0-rating-names-postgresql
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
