SET TIME ZONE 'Asia/Shanghai';
CREATE TABLE ledger_by_month (
    id bigint NOT NULL,
    sku_id bigint NOT NULL,
    order_id bigint,
    delta integer NOT NULL,
    reason text NOT NULL,
    created_at timestamptz NOT NULL,
    PRIMARY KEY (created_at, id)
) PARTITION BY RANGE (created_at);
CREATE TABLE ledger_202602 PARTITION OF ledger_by_month
    FOR VALUES FROM ('2026-02-01') TO ('2026-03-01');
CREATE TABLE ledger_202603 PARTITION OF ledger_by_month
    FOR VALUES FROM ('2026-03-01') TO ('2026-04-01');
INSERT INTO ledger_by_month SELECT id, sku_id, order_id, delta, reason, created_at FROM stock_movements;
ANALYZE ledger_by_month;
-- Check both sides of the month boundary without changing the eight source rows.
BEGIN;
INSERT INTO ledger_by_month VALUES
    (-2,101,NULL,1,'restock','2026-02-28 23:59:59.999999+08'),
    (-1,101,NULL,1,'restock','2026-03-01 00:00:00+08')
RETURNING id, tableoid::regclass AS routed_to;
ROLLBACK;
DO $boundary$
BEGIN
    INSERT INTO ledger_by_month VALUES (-3,101,NULL,1,'restock','2026-04-01 00:00:00+08');
    RAISE EXCEPTION 'Expected April to have no partition';
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE 'April has no matching partition (%)', SQLSTATE;
END
$boundary$;
SELECT tableoid::regclass AS partition, count(*) AS movements
FROM ledger_by_month GROUP BY 1 ORDER BY 1;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF)
    SELECT sum(delta) FROM ledger_by_month
    WHERE created_at >= '2026-03-01' AND created_at < '2026-04-01';
EXPLAIN (COSTS OFF) SELECT sum(delta) FROM ledger_by_month WHERE sku_id=101;
DO $$
BEGIN
    BEGIN
        ALTER TABLE ledger_by_month ADD UNIQUE (id);
        RAISE EXCEPTION 'Expected unique-index restriction';
    EXCEPTION WHEN feature_not_supported THEN
        RAISE NOTICE 'UNIQUE (id) rejected (%): %', SQLSTATE, SQLERRM;
    END;
END $$;
ALTER TABLE ledger_by_month DETACH PARTITION ledger_202602;
SELECT (SELECT count(*) FROM ledger_by_month) AS online_rows,
       (SELECT count(*) FROM ledger_202602) AS detached_rows;
