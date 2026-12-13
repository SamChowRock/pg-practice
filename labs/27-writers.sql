-- pgbench custom script: each iteration commits one old writer and one new writer.
INSERT INTO course_release.orders(total_cents) VALUES (711);
WITH k AS (SELECT nextval(pg_get_serial_sequence('course_release.orders','id')) AS id)
INSERT INTO course_release.orders(id,total_cents,order_no)
SELECT id,712,'O-'||id::text FROM k;
