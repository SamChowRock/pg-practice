\set ON_ERROR_STOP on
-- Same session and same snapshot across fetches. No new persistent relations.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
DECLARE export_batch NO SCROLL CURSOR FOR
SELECT id,created_at,total_cents FROM course_perf.orders WHERE customer_id=42
ORDER BY created_at,id;
FETCH 3 FROM export_batch;
FETCH 3 FROM export_batch;
CLOSE export_batch;
COMMIT;
BEGIN;
CREATE MATERIALIZED VIEW course_perf.report_demo AS
SELECT (created_at AT TIME ZONE 'Asia/Shanghai')::date AS order_day,count(*) AS orders,
 sum(total_cents) AS ordered_cents FROM course_perf.orders GROUP BY 1;
SELECT * FROM course_perf.report_demo ORDER BY order_day LIMIT 2;
INSERT INTO course_perf.orders(id,customer_id,created_at,status,total_cents)
VALUES(300001,42,'2030-01-01 12:00+08','pending',600);
SELECT count(*) AS before_refresh FROM course_perf.report_demo WHERE order_day='2030-01-01';
REFRESH MATERIALIZED VIEW course_perf.report_demo;
SELECT * FROM course_perf.report_demo WHERE order_day='2030-01-01';
ROLLBACK;
