\set ON_ERROR_STOP on
-- A logged table is needed to measure WAL; both arms start from empty and share this input.
BEGIN;
CREATE TABLE course_perf.write_base (LIKE course_perf.orders INCLUDING DEFAULTS);
ALTER TABLE course_perf.write_base ADD PRIMARY KEY (id);
CREATE TABLE course_perf.write_more (LIKE course_perf.write_base INCLUDING ALL);
CREATE INDEX ON course_perf.write_more(customer_id,created_at DESC,id DESC) INCLUDE(total_cents);
CREATE INDEX ON course_perf.write_more(created_at,id) WHERE status='pending';
EXPLAIN (ANALYZE, WAL, BUFFERS, TIMING OFF)
INSERT INTO course_perf.write_base SELECT * FROM course_perf.orders WHERE id<=10000;
EXPLAIN (ANALYZE, WAL, BUFFERS, TIMING OFF)
INSERT INTO course_perf.write_more SELECT * FROM course_perf.orders WHERE id<=10000;
ROLLBACK;
