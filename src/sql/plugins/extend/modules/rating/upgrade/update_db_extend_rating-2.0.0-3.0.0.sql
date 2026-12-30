--liquibase formatted sql
-- The script update_db_extend_rating-4.0.2-4.1.0.sql named below was renamed update_db_extend_rating-4.1.0-4.1.1.sql (its text here counts in the checksums).
-- changeset extend-rating:update_db_extend_rating-2.0.0-3.0.0-votes-from-history dbms:mariadb,mysql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = database() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_vote_history'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = database() AND table_name = 'extend_rating_v3'
-- comment: 3.0.0 stores one row per vote in extend_rating, where 2.x stored the totals of a resource and the votes in
-- extend_rating_vote_history; the next block drops that history. Its votes are copied here, before, in the new shape
-- (extend_rating_v3, which update_db_extend_rating-4.0.2-4.1.0.sql completes and puts in place of extend_rating).
-- The history is also kept in extend_rating_vote_history_v1_backup, for the site to check and then drop.
CREATE TABLE extend_rating_vote_history_v1_backup AS SELECT * FROM extend_rating_vote_history;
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
INSERT INTO extend_rating_v3 (rating_type, id_extender_history, id_resource, resource_type, user_guid, rating_value)
SELECT CASE m.vote_type WHEN '1' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.StarRating' WHEN '2' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' WHEN '3' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.SimpleRating' ELSE m.vote_type END,
       m.id_extender_history, m.id_resource, m.resource_type, m.user_guid, m.vote_value
FROM ( SELECT v.id_vote_history, v.id_extender_history, h.id_resource, h.resource_type, COALESCE(h.user_guid, '') AS user_guid, v.vote_value,
       COALESCE( (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(h.resource_type) AND x.id_resource = h.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(h.resource_type) AND '*' = x.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS CHAR) FROM extend_rating_config c WHERE c.id_extender = -1), '3' ) AS vote_type
       FROM extend_rating_vote_history v
       JOIN extend_resource_extender_history h ON h.id_history = v.id_extender_history AND h.extender_type = 'rating' ) m
ORDER BY m.id_vote_history;

-- changeset extend-rating:update_db_extend_rating-2.0.0-3.0.0-votes-from-history-postgresql dbms:postgresql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'extend_rating' AND column_name = 'vote_count'
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_vote_history'
-- precondition-sql-check expectedResult:0 SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = current_schema() AND table_name = 'extend_rating_v3'
-- comment: 3.0.0 stores one row per vote in extend_rating, where 2.x stored the totals of a resource and the votes in
-- extend_rating_vote_history; the next block drops that history. Its votes are copied here, before, in the new shape
-- (extend_rating_v3, which update_db_extend_rating-4.0.2-4.1.0.sql completes and puts in place of extend_rating).
-- The history is also kept in extend_rating_vote_history_v1_backup, for the site to check and then drop.
CREATE TABLE extend_rating_vote_history_v1_backup AS SELECT * FROM extend_rating_vote_history;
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
INSERT INTO extend_rating_v3 (rating_type, id_extender_history, id_resource, resource_type, user_guid, rating_value)
SELECT CASE m.vote_type WHEN '1' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.StarRating' WHEN '2' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' WHEN '3' THEN 'fr.paris.lutece.plugins.extend.modules.rating.business.SimpleRating' ELSE m.vote_type END,
       m.id_extender_history, m.id_resource, m.resource_type, m.user_guid, m.vote_value
FROM ( SELECT v.id_vote_history, v.id_extender_history, h.id_resource, h.resource_type, COALESCE(h.user_guid, '') AS user_guid, v.vote_value,
       COALESCE( (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(h.resource_type) AND x.id_resource = h.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_resource_extender x JOIN extend_rating_config c ON c.id_extender = x.id_extender WHERE x.extender_type = 'rating' AND LOWER(x.resource_type) = LOWER(h.resource_type) AND '*' = x.id_resource ORDER BY x.id_extender LIMIT 1),
             (SELECT CAST(c.id_vote_type AS VARCHAR(100)) FROM extend_rating_config c WHERE c.id_extender = -1), '3' ) AS vote_type
       FROM extend_rating_vote_history v
       JOIN extend_resource_extender_history h ON h.id_history = v.id_extender_history AND h.extender_type = 'rating' ) m
ORDER BY m.id_vote_history;

--changeset extend-rating:update_db_extend_rating-2.0.0-3.0.0.sql dbms:mariadb,mysql
--preconditions onFail:MARK_RAN onError:WARN
ALTER TABLE extend_rating MODIFY COLUMN id_rating int AUTO_INCREMENT;

ALTER TABLE extend_rating_config MODIFY COLUMN id_vote_type VARCHAR(100) DEFAULT '' NOT NULL;
update extend_rating_config set id_vote_type='fr.paris.lutece.plugins.extend.modules.rating.business.StarRating' where id_vote_type='1';
update extend_rating_config set id_vote_type='fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' where id_vote_type='2';
update extend_rating_config set id_vote_type='fr.paris.lutece.plugins.extend.modules.rating.business.SimpleRating' where id_vote_type='3';

DROP TABLE IF EXISTS extend_rating_vote_type;
DROP TABLE IF EXISTS extend_rating_vote_history;

ALTER TABLE extend_rating_config MODIFY COLUMN id_vote_type VARCHAR(100) DEFAULT '' NOT NULL;

-- changeset extend-rating:update_db_extend_rating-2.0.0-3.0.0-postgresql dbms:postgresql
-- preconditions onFail:MARK_RAN onError:MARK_RAN
-- precondition-sql-check expectedResult:1 SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'extend_rating_config' AND column_name = 'id_vote_type' AND data_type IN ('integer', 'smallint', 'bigint')
-- comment: the block above is written for MariaDB and MySQL only (MODIFY COLUMN): the same upgrade for PostgreSQL. The
-- identifier of extend_rating gets no sequence: update_db_extend_rating-4.0.2-4.1.0.sql replaces that table.
ALTER TABLE extend_rating_config ALTER COLUMN id_vote_type DROP DEFAULT;
ALTER TABLE extend_rating_config ALTER COLUMN id_vote_type TYPE VARCHAR(100) USING CAST(id_vote_type AS VARCHAR(100));
ALTER TABLE extend_rating_config ALTER COLUMN id_vote_type SET DEFAULT '';
UPDATE extend_rating_config SET id_vote_type = 'fr.paris.lutece.plugins.extend.modules.rating.business.StarRating' WHERE id_vote_type = '1';
UPDATE extend_rating_config SET id_vote_type = 'fr.paris.lutece.plugins.extend.modules.rating.business.ThumbRating' WHERE id_vote_type = '2';
UPDATE extend_rating_config SET id_vote_type = 'fr.paris.lutece.plugins.extend.modules.rating.business.SimpleRating' WHERE id_vote_type = '3';
DROP TABLE IF EXISTS extend_rating_vote_type;
DROP TABLE IF EXISTS extend_rating_vote_history;
