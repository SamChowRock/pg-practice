\set ON_ERROR_STOP on
\pset pager off
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;

\echo '用随题提供的两条独立请求验收种子库。第二条是故意留下的待回补样本。'
WITH expected(customer_id, checkout_key, cents) AS (
    VALUES (1,'seed-1',10000),(3,'lab-filter-1',4000)
)
SELECT e.checkout_key, e.cents AS expected_cents, o.id AS found_order,
       o.total_cents AS found_cents,
       CASE WHEN o.id IS NULL THEN 'missing'
            WHEN o.total_cents <> e.cents THEN 'amount_diff'
            ELSE 'matched' END AS verdict
FROM expected e LEFT JOIN public.orders o
  ON o.customer_id=e.customer_id AND o.checkout_key=e.checkout_key
ORDER BY e.customer_id;

\echo '只改左侧请求清单中的金额，区分缺单与差一分'
WITH expected(customer_id, checkout_key, cents) AS (
    VALUES (1,'seed-1',9999),(3,'lab-filter-1',4000)
)
SELECT e.checkout_key, o.total_cents - e.cents AS actual_minus_expected
FROM expected e LEFT JOIN public.orders o
  ON o.customer_id=e.customer_id AND o.checkout_key=e.checkout_key
WHERE o.id IS NULL OR o.total_cents IS DISTINCT FROM e.cents
ORDER BY e.customer_id;

\echo '教学构造的一百次请求，性能分位数按成功请求、错误率按全部请求计算'
WITH samples(ok,latency_ms) AS (
    SELECT true,10 FROM generate_series(1,95)
    UNION ALL SELECT true,90 FROM generate_series(1,4)
    UNION ALL SELECT false,NULL::integer
)
SELECT count(*) AS attempts,
       count(*) FILTER (WHERE NOT ok) AS failures,
       round(100.0*count(*) FILTER (WHERE NOT ok)/count(*),2) AS error_pct,
       percentile_disc(0.95) WITHIN GROUP (ORDER BY latency_ms)
           FILTER (WHERE ok) AS success_p95,
       percentile_disc(0.99) WITHIN GROUP (ORDER BY latency_ms)
           FILTER (WHERE ok) AS success_p99
FROM samples;
COMMIT;
