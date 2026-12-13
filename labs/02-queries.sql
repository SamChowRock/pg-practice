-- 从项目根目录载入环境后，用 psql -X -f 运行本文件。

\set ON_ERROR_STOP on

SET TIME ZONE 'Asia/Shanghai';

\echo 24　多表连接与一条订单变成多行的原因

SELECT c.id AS customer_id, c.display_name, o.id AS order_id
FROM public.customers AS c
LEFT JOIN public.orders AS o ON o.customer_id = c.id
ORDER BY c.id, o.id;

SELECT c.id, count(*) AS joined_rows, count(o.id) AS orders
FROM public.customers c
LEFT JOIN public.orders o ON o.customer_id = c.id
GROUP BY c.id ORDER BY c.id;

SELECT c.id, count(i.sku_id) AS line_count
FROM public.customers c
LEFT JOIN public.orders o ON o.customer_id = c.id
LEFT JOIN public.order_items i ON i.order_id = o.id
GROUP BY c.id ORDER BY c.id;

\echo 25　聚合与报表口径

SELECT count(*) AS joined_rows,
       sum(i.quantity * i.unit_price_cents) AS reported_cents
FROM public.order_items i
JOIN public.payment_attempts p ON p.order_id = i.order_id
WHERE i.order_id = 1001;

SELECT order_id, count(*) AS lines, sum(quantity) AS units,
       sum(quantity * unit_price_cents) AS item_cents
FROM public.order_items GROUP BY order_id ORDER BY order_id;

SELECT order_id, count(*) AS attempts,
       count(*) FILTER (WHERE applied_at IS NOT NULL) AS applied_count,
       sum(amount_cents) FILTER (WHERE applied_at IS NOT NULL) AS paid_cents
FROM public.payment_attempts GROUP BY order_id ORDER BY order_id;

SELECT (applied_at AT TIME ZONE 'Asia/Shanghai')::date AS business_day,
       count(*) AS receipts, sum(amount_cents) AS receipts_cents
FROM public.payment_attempts
WHERE applied_at IS NOT NULL
GROUP BY 1
HAVING sum(amount_cents) >= 10000
ORDER BY business_day;

\echo 26　子查询、集合与分步查询

SELECT c.id, c.display_name FROM public.customers c
WHERE EXISTS (
    SELECT 1 FROM public.orders o
    JOIN public.order_items i ON i.order_id = o.id
    WHERE o.customer_id = c.id AND o.status = 'paid' AND i.sku_id = 101
) ORDER BY c.id;

SELECT c.id, c.display_name FROM public.customers c
WHERE NOT EXISTS (
    SELECT 1 FROM public.orders o WHERE o.customer_id = c.id
) ORDER BY c.id;

WITH a(id) AS (VALUES (1),(1),(2)), b(id) AS (VALUES (2),(3))
SELECT id FROM a UNION ALL SELECT id FROM b ORDER BY id;

WITH items AS (
    SELECT order_id, count(*) AS lines,
           sum(quantity::numeric * unit_price_cents) AS cents
    FROM public.order_items GROUP BY order_id
), payments AS (
    SELECT order_id, count(*) AS attempts,
           count(*) FILTER (WHERE applied_at IS NOT NULL) AS applied_count,
           sum(amount_cents) FILTER (WHERE applied_at IS NOT NULL) AS received
    FROM public.payment_attempts GROUP BY order_id
)
SELECT o.id, i.lines, i.cents, coalesce(p.attempts,0) AS attempts,
       coalesce(p.applied_count,0) AS applied_count, coalesce(p.received,0) AS received
FROM public.orders o
LEFT JOIN items i ON i.order_id = o.id
LEFT JOIN payments p ON p.order_id = o.id
ORDER BY o.id;

SELECT sum(cents) AS expected, sum(DISTINCT cents) AS deduplicated
FROM (VALUES (101,3000),(102,3000)) AS receipt(sku_id,cents);

\echo 27　窗口函数与时间序列

WITH ranked AS (
    SELECT id, customer_id, created_at,
           row_number() OVER (
               PARTITION BY customer_id ORDER BY created_at DESC, id DESC
           ) AS rn
    FROM public.orders
)
SELECT customer_id, id FROM ranked WHERE rn = 1 ORDER BY customer_id;

SELECT customer_id, id,
       created_at - lag(created_at) OVER (
           PARTITION BY customer_id ORDER BY created_at, id
       ) AS since_previous
FROM public.orders ORDER BY customer_id, created_at, id;

WITH daily_sales AS (
    SELECT (o.paid_at AT TIME ZONE 'Asia/Shanghai')::date AS day, i.sku_id,
           sum(i.quantity) AS units
    FROM public.orders o JOIN public.order_items i ON i.order_id = o.id
    WHERE o.status = 'paid'
    GROUP BY 1, i.sku_id
), placed AS (
    SELECT day, sku_id, units,
           rank() OVER (PARTITION BY day ORDER BY units DESC) AS place
    FROM daily_sales
)
SELECT * FROM placed WHERE place <= 3 ORDER BY day, place, sku_id;

WITH daily(day,sku,units) AS (VALUES
  (DATE '2026-03-01',101,8),(DATE '2026-03-01',102,6),
  (DATE '2026-03-01',103,5),(DATE '2026-03-01',104,5),
  (DATE '2026-03-01',105,2)
)
SELECT sku, units,
       rank() OVER (PARTITION BY day ORDER BY units DESC) AS place,
       row_number() OVER (PARTITION BY day ORDER BY units DESC,sku) AS seq
FROM daily ORDER BY units DESC,sku;

SELECT id, total_cents,
       sum(total_cents) OVER (
          ORDER BY created_at,id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_order_cents
FROM public.orders ORDER BY created_at,id;

SELECT (t AT TIME ZONE 'Asia/Shanghai')::date AS day, count(*)
FROM (VALUES (TIMESTAMPTZ '2026-03-01 15:59:59+00'),
             (TIMESTAMPTZ '2026-03-01 16:00:00+00')) AS payments(t)
GROUP BY 1 ORDER BY 1;

\echo 28　列表、详情与稳定翻页

SELECT id, created_at FROM public.orders
ORDER BY created_at DESC,id DESC LIMIT 2 OFFSET 0;
SELECT id, created_at FROM public.orders
ORDER BY created_at DESC,id DESC LIMIT 2 OFFSET 2;

SELECT id,created_at FROM public.orders
WHERE (created_at,id) < (TIMESTAMPTZ '2026-03-02 10:00+08',1002)
ORDER BY created_at DESC,id DESC LIMIT 2;

WITH page AS (
    SELECT id,created_at FROM public.orders
    ORDER BY created_at DESC,id DESC LIMIT 2 OFFSET 1
)
SELECT p.id,i.sku_id,i.quantity,i.unit_price_cents
FROM page p LEFT JOIN public.order_items i ON i.order_id = p.id
ORDER BY p.created_at DESC,p.id DESC,i.sku_id;

BEGIN;
CREATE TEMP TABLE browsing ON COMMIT DROP AS
SELECT id,created_at FROM public.orders;
SELECT id FROM browsing ORDER BY created_at DESC,id DESC LIMIT 2;
INSERT INTO browsing VALUES (1004,TIMESTAMPTZ '2026-03-03 10:00+08');
SELECT id FROM browsing ORDER BY created_at DESC,id DESC LIMIT 2 OFFSET 2;
SELECT id FROM browsing
WHERE (created_at,id) < (TIMESTAMPTZ '2026-03-02 10:00+08',1002)
ORDER BY created_at DESC,id DESC LIMIT 2;
DELETE FROM browsing WHERE id IN (1004,1003);
SELECT id FROM browsing ORDER BY created_at DESC,id DESC LIMIT 2 OFFSET 2;
SELECT id FROM browsing
WHERE (created_at,id) < (TIMESTAMPTZ '2026-03-02 10:00+08',1002)
ORDER BY created_at DESC,id DESC LIMIT 2;
ROLLBACK;
