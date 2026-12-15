\set ON_ERROR_STOP on
\pset pager off
-- 两张演练表只用订单头的五列。退出此事务后，课程库原有索引保持不变。
BEGIN;
CREATE TABLE course_perf.feed_key (
    id bigint PRIMARY KEY, customer_id bigint NOT NULL, created_at timestamptz NOT NULL,
    status text NOT NULL, total_cents bigint NOT NULL DEFAULT 0
) WITH (fillfactor=70);
CREATE TABLE course_perf.feed_amount (LIKE course_perf.feed_key INCLUDING ALL)
    WITH (fillfactor=70);
CREATE INDEX feed_key_time ON course_perf.feed_key (customer_id,created_at DESC,id DESC);
CREATE INDEX feed_amount_time ON course_perf.feed_amount (customer_id,created_at DESC,id DESC)
    INCLUDE (total_cents);

-- 保持同一批 10000 张单、同一写入顺序，分开观察插入和填金额。
\echo 'A 只用排序键'
EXPLAIN (ANALYZE, WAL, BUFFERS, TIMING OFF)
INSERT INTO course_perf.feed_key (id,customer_id,created_at,status)
SELECT id,customer_id,created_at,status FROM course_perf.orders WHERE id<=10000 ORDER BY id;
EXPLAIN (ANALYZE, WAL, BUFFERS, TIMING OFF)
UPDATE course_perf.feed_key SET total_cents=100+id%10000;

\echo 'B 同一排序键再附带金额'
EXPLAIN (ANALYZE, WAL, BUFFERS, TIMING OFF)
INSERT INTO course_perf.feed_amount (id,customer_id,created_at,status)
SELECT id,customer_id,created_at,status FROM course_perf.orders WHERE id<=10000 ORDER BY id;
EXPLAIN (ANALYZE, WAL, BUFFERS, TIMING OFF)
UPDATE course_perf.feed_amount SET total_cents=100+id%10000;

SELECT relname,n_tup_ins,n_tup_upd,n_tup_hot_upd FROM pg_stat_xact_user_tables
WHERE schemaname='course_perf' AND relname IN ('feed_key','feed_amount') ORDER BY relname;
ANALYZE course_perf.feed_key;
ANALYZE course_perf.feed_amount;

-- 每页 20 张单，第 21 张供接口判断是否还有下一页。
\echo '1 同名输出列参与排序'
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,customer_id,status,total_cents,
       to_char(created_at AT TIME ZONE 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS created_at
FROM course_perf.feed_key AS o WHERE customer_id=1
ORDER BY created_at DESC,id DESC LIMIT 21;

\echo '2 指定用原始时间列排序'
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,customer_id,status,total_cents,
       to_char(created_at AT TIME ZONE 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS created_at
FROM course_perf.feed_key AS o WHERE customer_id=1
ORDER BY o.created_at DESC,id DESC LIMIT 21;

\echo '3 同一查询，换附带金额的索引'
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF)
SELECT id,customer_id,status,total_cents,
       to_char(created_at AT TIME ZONE 'UTC','YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS created_at
FROM course_perf.feed_amount AS o WHERE customer_id=1
ORDER BY o.created_at DESC,id DESC LIMIT 21;
ROLLBACK;
