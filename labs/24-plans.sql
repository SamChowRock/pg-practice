\set ON_ERROR_STOP on
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,created_at,total_cents FROM course_perf.orders WHERE customer_id=42
ORDER BY created_at DESC,id DESC LIMIT 20;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,created_at,total_cents FROM course_perf.orders WHERE customer_id=1
ORDER BY created_at DESC,id DESC LIMIT 20;
-- A one-session switch exposes the alternatives; never alter cluster settings here.
BEGIN;
SET LOCAL max_parallel_workers_per_gather=0;
SET LOCAL enable_hashjoin=off;
SET LOCAL enable_mergejoin=off;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT o.id,b.id FROM course_perf.orders o JOIN course_perf.buyers b
  ON b.id=o.customer_id WHERE o.id BETWEEN 1 AND 4;
SET LOCAL enable_hashjoin=on;
SET LOCAL enable_mergejoin=on;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT count(*) FROM course_perf.orders o JOIN course_perf.buyers b ON b.id=o.customer_id;
SET LOCAL enable_hashjoin=off;
SET LOCAL enable_nestloop=off;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT count(*) FROM course_perf.orders o JOIN course_perf.buyers b ON b.id=o.customer_id;
ROLLBACK;
