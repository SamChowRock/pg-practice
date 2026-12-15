#!/usr/bin/env bash
# 在项目根目录先 source scripts/env.sh。每一轮只写自己的新目录。
set -euo pipefail
umask 077
folder=$(mktemp -d "${PGCOURSE_HOME:?请先载入课程环境}/export-44.XXXXXXXX")
echo "本次核对目录 $folder"
cd "$folder"

psql -X -q -P pager=off -v ON_ERROR_STOP=1 <<'SQL'
BEGIN ISOLATION LEVEL REPEATABLE READ;
SET LOCAL TIME ZONE 'UTC';
CREATE TEMP VIEW wanted AS
    SELECT id,created_at,total_cents FROM course_perf.orders WHERE customer_id=42;
CREATE TEMP TABLE loaded (id bigint PRIMARY KEY, created_at timestamptz, total_cents integer);
CREATE TEMP VIEW comparison AS
    SELECT (SELECT count(*) FROM wanted) AS expected_rows,
           (SELECT sum(total_cents) FROM wanted) AS expected_cents,
           (SELECT count(*) FROM loaded) AS file_rows,
           (SELECT sum(total_cents) FROM loaded) AS file_cents,
           (SELECT count(*) FROM wanted w FULL JOIN loaded l USING(id)
            WHERE w.id IS NULL OR l.id IS NULL
               OR (w.created_at,w.total_cents) IS DISTINCT FROM (l.created_at,l.total_cents)
           ) AS differences;

-- 同一快照，表头加 100 条。此样本三个字段都不含换行。
SELECT count(*) AS orders,sum(total_cents) AS cents FROM wanted;
\copy (SELECT * FROM wanted ORDER BY created_at,id) TO 'orders.part.csv' WITH (FORMAT csv, HEADER)
\! head -n 71 orders.part.csv > short.csv
\if :SHELL_ERROR
    DO $$ BEGIN RAISE EXCEPTION 'Could not create short.csv'; END $$;
\endif
\echo '只写完前 70 条'
\copy loaded FROM 'short.csv' WITH (FORMAT csv, HEADER MATCH)
TABLE comparison;
DO $$ BEGIN
    IF NOT (SELECT file_rows=70 AND differences>0 FROM comparison) THEN
        RAISE EXCEPTION 'Check the 100-order fixture and the truncated file';
    END IF;
END $$;

TRUNCATE loaded;
-- 两个订单金额交换，行数、金额合计都不变。
CREATE TEMP VIEW swapped AS
    SELECT w.id, w.created_at, other.total_cents
    FROM wanted w JOIN wanted other
      ON other.id = CASE w.id WHEN 81 THEN 2081 WHEN 2081 THEN 81 ELSE w.id END;
\copy (SELECT * FROM swapped ORDER BY created_at,id) TO 'swapped.csv' WITH (FORMAT csv, HEADER)
\echo '把 81 和 2081 的金额互换'
\copy loaded FROM 'swapped.csv' WITH (FORMAT csv, HEADER MATCH)
TABLE comparison;
SELECT w.id, w.total_cents AS expected, l.total_cents AS received
FROM wanted w JOIN loaded l USING (id)
WHERE w.total_cents IS DISTINCT FROM l.total_cents ORDER BY w.id;
DO $$ BEGIN
    IF NOT (SELECT file_rows=expected_rows AND file_cents=expected_cents AND differences=2
            FROM comparison) THEN
        RAISE EXCEPTION 'Expected two swapped amounts';
    END IF;
END $$;

TRUNCATE loaded;
\echo '读回完整文件'
\copy loaded FROM 'orders.part.csv' WITH (FORMAT csv, HEADER MATCH)
TABLE comparison;
DO $$ BEGIN
    IF NOT (SELECT expected_rows=100 AND expected_cents=418100 AND differences=0
            FROM comparison) THEN
        RAISE EXCEPTION 'Export does not match the chapter 41 fixture or the file differs';
    END IF;
END $$;
COMMIT;
SQL

mv orders.part.csv orders.csv
echo "已验收 $folder/orders.csv"
