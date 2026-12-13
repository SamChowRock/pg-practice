\set ON_ERROR_STOP on
CREATE INDEX IF NOT EXISTS course_perf_customer_list ON course_perf.orders
 (customer_id,created_at DESC,id DESC) INCLUDE (total_cents);
CREATE INDEX IF NOT EXISTS course_perf_pending ON course_perf.orders
 (created_at,id) WHERE status='pending';
SELECT indexrelname, pg_size_pretty(pg_relation_size(indexrelid)) AS size
FROM pg_stat_user_indexes WHERE relid='course_perf.orders'::regclass ORDER BY indexrelname;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,created_at,total_cents FROM course_perf.orders WHERE customer_id=42
ORDER BY created_at DESC,id DESC LIMIT 20;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT total_cents FROM course_perf.orders WHERE status='paid';
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id FROM course_perf.orders WHERE status='pending' ORDER BY created_at,id LIMIT 20;
