\set ON_ERROR_STOP on
SET TIME ZONE 'UTC';
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,created_at,total_cents FROM course_perf.orders WHERE customer_id=1
ORDER BY created_at DESC,id DESC OFFSET 80000 LIMIT 20;
-- Capture the previous page's last row once to reproduce the same page.
SELECT created_at AS boundary_time,id AS boundary_id FROM course_perf.orders
WHERE customer_id=1 ORDER BY created_at DESC,id DESC OFFSET 79999 LIMIT 1 \gset
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,created_at,total_cents FROM course_perf.orders WHERE customer_id=1
 AND (created_at,id)<(:'boundary_time'::timestamptz,:boundary_id)
ORDER BY created_at DESC,id DESC LIMIT 20;
