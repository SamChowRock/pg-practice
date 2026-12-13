\set ON_ERROR_STOP on
BEGIN;
SET LOCAL lock_timeout='500ms';
SET LOCAL statement_timeout='5s';
SELECT done_id AS lo, least(done_id+500,stop_id) AS hi FROM course_release.progress
WHERE task='number' FOR UPDATE \gset
WITH changed AS (
 UPDATE course_release.orders SET order_no='O-'||id::text
 WHERE id>:lo AND id<=:hi AND order_no IS NULL RETURNING id
) SELECT count(*) AS changed FROM changed;
UPDATE course_release.progress SET done_id=:hi WHERE task='number';
COMMIT;
SELECT * FROM course_release.progress;
