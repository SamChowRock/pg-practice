\set ON_ERROR_STOP on
SELECT count(*) FILTER (WHERE order_no IS NULL) AS missing,
       count(order_no)-count(DISTINCT order_no) AS duplicates
FROM course_release.orders;
SET lock_timeout='2s';
ALTER TABLE course_release.orders VALIDATE CONSTRAINT number_present;
-- psql default autocommit; do not add BEGIN here.
CREATE UNIQUE INDEX CONCURRENTLY release_number_uq ON course_release.orders(order_no);
BEGIN;
ALTER TABLE course_release.orders ADD CONSTRAINT release_number_uq UNIQUE USING INDEX release_number_uq;
ALTER TABLE course_release.orders ALTER COLUMN order_no SET NOT NULL;
ALTER TABLE course_release.orders DROP CONSTRAINT number_present;
COMMIT;
INSERT INTO course_release.orders(total_cents) VALUES(42) RETURNING id,order_no;
