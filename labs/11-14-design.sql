\set ON_ERROR_STOP on
\pset pager off
BEGIN;
SET LOCAL TIME ZONE 'Asia/Shanghai';

\echo '29 · 在同一张客服清单中核对订单、明细和入账'
WITH detail AS (
    SELECT order_id, count(*) AS lines, sum(quantity) AS units,
           sum(quantity::numeric * unit_price_cents) AS ordered_cents
    FROM public.order_items GROUP BY order_id
), cash AS (
    SELECT order_id, count(*) AS attempts,
           sum(amount_cents) FILTER (WHERE applied_at IS NOT NULL) AS applied_cents
    FROM public.payment_attempts GROUP BY order_id
)
SELECT o.id, o.status, d.lines, d.units, d.ordered_cents,
       coalesce(c.attempts,0) AS attempts, coalesce(c.applied_cents,0) AS applied_cents
FROM public.orders o JOIN detail d ON d.order_id = o.id
LEFT JOIN cash c ON c.order_id = o.id
WHERE o.id IN (1001,1002,1003) ORDER BY o.id;

\echo '30 · 在保存点内改变目录价格，核对历史成交快照'
SAVEPOINT shelf_price;
UPDATE public.skus SET current_price_cents=3700 WHERE id=101;
SELECT i.order_id, i.quantity, i.unit_price_cents AS sold_price,
       s.current_price_cents AS shelf_price,
       i.quantity::numeric * i.unit_price_cents AS sold_subtotal
FROM public.order_items i JOIN public.skus s ON s.id=i.sku_id
WHERE i.order_id=1001 AND i.sku_id=101;
ROLLBACK TO shelf_price;

\echo '31 · 时间边界、金额中间类型与只约束一个子集的索引'
WITH events(instant) AS (
    VALUES (timestamptz '2026-03-01 00:00:00+08'),
           (timestamptz '2026-03-01 00:00:00+08' - interval '1 microsecond')
)
SELECT instant AT TIME ZONE 'UTC' AS utc_clock,
       (instant AT TIME ZONE 'Asia/Shanghai')::date AS business_day
FROM events ORDER BY instant;

SELECT pg_typeof(2::integer * 4000::bigint) AS native_product,
       3::numeric * 4000000000000000000::bigint AS wide_product;
DO $arithmetic$
BEGIN
    PERFORM (3::integer * 4000000000000000000::bigint)::numeric;
    RAISE EXCEPTION '预期中间乘积超过 bigint';
EXCEPTION WHEN numeric_value_out_of_range THEN
    RAISE NOTICE '先进行 bigint 乘法时的 SQLSTATE 为 %', SQLSTATE;
END
$arithmetic$;

SELECT indexrelid::regclass AS index_name, indisunique,
       pg_get_expr(indpred,indrelid) AS included_rows
FROM pg_index WHERE indexrelid='public.one_applied_payment_per_order'::regclass;

\echo '32 · 订单取消前后，相同 SKU 在两个历史截点的可售量'
WITH cuts(at_time) AS (
    VALUES (timestamptz '2026-03-02 10:05+08'),
           (timestamptz '2026-03-02 10:15+08')
)
SELECT c.at_time, count(m.id) AS movements, sum(m.delta) AS available_qty
FROM cuts c LEFT JOIN public.stock_movements m
  ON m.sku_id=102 AND m.created_at<=c.at_time
GROUP BY c.at_time ORDER BY c.at_time;
ROLLBACK;
