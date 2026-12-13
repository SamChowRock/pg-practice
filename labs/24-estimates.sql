\set ON_ERROR_STOP on
BEGIN;
CREATE TEMP TABLE routing AS SELECT n AS id,n%100 AS zone,n%100 AS warehouse
FROM generate_series(1,100000) g(n);
ANALYZE routing;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id FROM routing WHERE zone=3 AND warehouse=3;
CREATE STATISTICS routing_dependency (dependencies) ON zone,warehouse FROM routing;
ANALYZE routing;
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id FROM routing WHERE zone=3 AND warehouse=3;
CREATE INDEX ON routing(zone);
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF) SELECT id FROM routing WHERE zone=3;
ROLLBACK;
