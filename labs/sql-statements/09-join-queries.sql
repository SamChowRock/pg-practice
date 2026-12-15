-- 第 09 章　后端列表、逐组取最新与历史匹配
-- 在课程库的同一连接中按顺序执行。

-- 页长为二，第二张单的滤纸去哪了
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
), sample_items(order_id, sku_id, quantity) AS (
    VALUES (41, 101, 1), (42, 103, 2), (42, 102, 1), (43, 102, 1), (43, 101, 2)
)
SELECT o.id AS order_id, i.sku_id, i.quantity
FROM sample_orders AS o
LEFT JOIN sample_items AS i ON i.order_id = o.id
ORDER BY o.created_at DESC, o.id DESC, i.sku_id
LIMIT 2;

WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
), sample_items(order_id, sku_id, quantity) AS (
    VALUES (41, 101, 1), (42, 103, 2), (42, 102, 1), (43, 102, 1), (43, 101, 2)
), page AS (
    SELECT id, created_at FROM sample_orders
    ORDER BY created_at DESC, id DESC
    LIMIT 2
)
SELECT p.id AS order_id, i.sku_id, i.quantity
FROM page AS p
LEFT JOIN sample_items AS i ON i.order_id = p.id
ORDER BY p.created_at DESC, p.id DESC, i.sku_id;

-- 把每张订单交付为一行，明细装进 JSON 数组
-- 没有商品的卡片该返回什么
WITH orders(id) AS (VALUES (44)),
     items(order_id, sku_id) AS (VALUES (43, 101))
SELECT jsonb_agg(i.sku_id) AS raw_skus,
       jsonb_agg(jsonb_build_object('sku_id', i.sku_id)) AS raw_objects,
       jsonb_agg(i.sku_id) FILTER (WHERE i.order_id IS NOT NULL) AS filtered,
       COALESCE(jsonb_agg(i.sku_id) FILTER (WHERE i.order_id IS NOT NULL),
                '[]'::jsonb) AS as_array
FROM orders AS o
LEFT JOIN items AS i ON i.order_id = o.id
GROUP BY o.id;

-- 一张订单占一行，下一页从哪里接
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
), sample_items(order_id, sku_id, quantity) AS (
    VALUES (41, 101, 1), (42, 103, 2), (42, 102, 1), (43, 102, 1), (43, 101, 2)
), page AS (
    SELECT id, created_at FROM sample_orders
    ORDER BY created_at DESC, id DESC
    LIMIT 2
)
SELECT p.id::text AS order_id, p.created_at,
       COALESCE(
           jsonb_agg(jsonb_build_object('sku_id', i.sku_id::text, 'quantity', i.quantity)
                     ORDER BY i.sku_id) FILTER (WHERE i.order_id IS NOT NULL),
           '[]'::jsonb
       ) AS items
FROM page AS p
LEFT JOIN sample_items AS i ON i.order_id = p.id
GROUP BY p.id, p.created_at
ORDER BY p.created_at DESC, p.id DESC;

-- 每位客户最近一单，LIMIT 应该替谁数
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
)
SELECT c.id AS customer_id, latest.id AS order_id
FROM public.customers AS c
LEFT JOIN (
    SELECT id, customer_id FROM sample_orders
    ORDER BY created_at DESC, id DESC
    LIMIT 1
) AS latest ON latest.customer_id = c.id
WHERE c.id IN (1, 2, 3)
ORDER BY c.id;

WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
)
SELECT c.id AS customer_id, latest.id AS order_id
FROM public.customers AS c
LEFT JOIN LATERAL (
    SELECT o.id, o.created_at
    FROM sample_orders AS o
    WHERE o.customer_id = c.id
    ORDER BY o.created_at DESC, o.id DESC
    LIMIT 1
) AS latest ON true
WHERE c.id IN (1, 2, 3)
ORDER BY c.id, latest.created_at DESC, latest.id DESC;

-- 用同一条查询接受一批客户号
PREPARE join06_recent(bigint[], integer) AS
SELECT c.id AS customer_id, recent.id AS order_id
FROM public.customers AS c
LEFT JOIN LATERAL (
    SELECT o.id, o.created_at
    FROM public.orders AS o
    WHERE o.customer_id = c.id AND o.id IN (1001, 1002, 1003)
    ORDER BY o.created_at DESC, o.id DESC
    LIMIT $2
) AS recent ON true
WHERE c.id = ANY($1)
ORDER BY c.id, recent.created_at DESC, recent.id DESC;

EXECUTE join06_recent(ARRAY[1, 2, 3]::bigint[], 2);
DEALLOCATE join06_recent;

-- 同一货号有两个价格版本，下单时该取哪一个
WITH price_history(version_id, sku_id, valid_from, valid_to, cents) AS (
    VALUES (1, 101, TIMESTAMPTZ '2026-03-01 00:00+08', TIMESTAMPTZ '2026-03-02 10:00+08', 3000),
           (2, 101, TIMESTAMPTZ '2026-03-02 10:00+08', NULL::timestamptz, 3500),
           (3, 102, TIMESTAMPTZ '2026-03-02 10:00+08', NULL::timestamptz, 4000)
)
SELECT o.id AS order_id, i.sku_id, i.unit_price_cents AS sold_cents,
       h.version_id, h.cents AS catalog_cents
FROM public.orders AS o
JOIN public.order_items AS i ON i.order_id = o.id
LEFT JOIN price_history AS h
  ON h.sku_id = i.sku_id
 AND h.valid_from <= o.created_at
 AND (o.created_at < h.valid_to OR h.valid_to IS NULL)
WHERE o.id IN (1001, 1002, 1003)
ORDER BY o.id, i.sku_id, h.version_id;

-- 查出缺档和重叠的价格版本
WITH price_history(version_id, sku_id, valid_from, valid_to, cents) AS (
    VALUES (1, 101, TIMESTAMPTZ '2026-03-01 00:00+08', TIMESTAMPTZ '2026-03-02 10:00+08', 3000),
           (2, 101, TIMESTAMPTZ '2026-03-02 10:00+08', NULL::timestamptz, 3500),
           (3, 102, TIMESTAMPTZ '2026-03-02 10:00+08', NULL::timestamptz, 4000),
           (4, 101, TIMESTAMPTZ '2026-03-02 09:00+08', TIMESTAMPTZ '2026-03-02 11:00+08', 3300)
), matched AS (
    SELECT o.id AS order_id, i.sku_id, h.version_id
    FROM public.orders AS o
    JOIN public.order_items AS i ON i.order_id = o.id
    LEFT JOIN price_history AS h
      ON h.sku_id = i.sku_id
     AND h.valid_from <= o.created_at
     AND (o.created_at < h.valid_to OR h.valid_to IS NULL)
    WHERE o.id IN (1001, 1002, 1003)
)
SELECT order_id, sku_id, count(version_id) AS matches,
       COALESCE(jsonb_agg(version_id ORDER BY version_id)
                FILTER (WHERE version_id IS NOT NULL), '[]'::jsonb) AS version_ids
FROM matched
GROUP BY order_id, sku_id
HAVING count(version_id) <> 1
ORDER BY order_id, sku_id;

-- 练习一　同一时刻还有下一张单，把第二页交给仓库
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
), sample_items(order_id, sku_id, quantity) AS (
    VALUES (41, 101, 1), (42, 103, 2), (42, 102, 1), (43, 102, 1), (43, 101, 2)
), page AS (
    SELECT id, created_at FROM sample_orders
    WHERE (created_at, id) < (TIMESTAMPTZ '2026-03-02 10:00+08', 43)
    ORDER BY created_at DESC, id DESC LIMIT 2
)
SELECT p.id AS order_id, count(i.sku_id) AS sku_count,
       COALESCE(sum(i.quantity), 0) AS units
FROM page AS p
LEFT JOIN sample_items AS i ON i.order_id = p.id
GROUP BY p.id, p.created_at
ORDER BY p.created_at DESC, p.id DESC;

-- 练习二　每种规格分别取最近的库存占用
WITH requested(sku_id, take_n) AS (
    VALUES (101, 2), (102, 1), (103, 2)
)
SELECT r.sku_id, recent.order_id, -recent.delta AS reserved_units
FROM requested AS r
LEFT JOIN LATERAL (
    SELECT m.order_id, m.delta, m.created_at, m.id
    FROM public.stock_movements AS m
    WHERE m.sku_id = r.sku_id AND m.reason = 'reserve'
      AND m.order_id IN (1001, 1002, 1003)
    ORDER BY m.created_at DESC, m.id DESC
    LIMIT r.take_n
) AS recent ON true
ORDER BY r.sku_id, recent.created_at DESC, recent.id DESC;

-- 练习三　没有人下单，也找出整段缺价或重复报价的时间
WITH schedule(version_id, from_hour, to_hour) AS (
    VALUES (1, 9, 12), (2, 11, 13), (3, 14, 18)
), boundaries(t) AS (
    VALUES (8), (18)
    UNION SELECT from_hour FROM schedule
    UNION SELECT to_hour FROM schedule
), spans AS (
    SELECT a.t AS from_hour, min(b.t) AS to_hour
    FROM boundaries AS a
    JOIN boundaries AS b ON b.t > a.t
    GROUP BY a.t
)
SELECT s.from_hour, s.to_hour, count(p.version_id) AS matches
FROM spans AS s
LEFT JOIN schedule AS p ON p.from_hour <= s.from_hour AND s.from_hour < p.to_hour
GROUP BY s.from_hour, s.to_hour
HAVING count(p.version_id) <> 1
ORDER BY s.from_hour;

-- 综合交付　客户有一张空单，与客户从未下单
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
), sample_items(order_id, sku_id, quantity) AS (
    VALUES (41, 101, 1), (42, 103, 2), (42, 102, 1), (43, 102, 1), (43, 101, 2)
), latest AS (
    SELECT c.id AS customer_id, picked.id AS order_id
    FROM public.customers AS c
    LEFT JOIN LATERAL (
        SELECT o.id FROM sample_orders AS o
        WHERE o.customer_id = c.id
        ORDER BY o.created_at DESC, o.id DESC LIMIT 1
    ) AS picked ON true
    WHERE c.id IN (1, 2, 3)
)
SELECT l.customer_id,
       CASE WHEN l.order_id IS NOT NULL THEN
           jsonb_build_object(
               'order_id', l.order_id::text,
               'items', COALESCE(
                   jsonb_agg(jsonb_build_object('sku_id', i.sku_id::text, 'quantity', i.quantity)
                             ORDER BY i.sku_id) FILTER (WHERE i.order_id IS NOT NULL),
                   '[]'::jsonb
               )
           )
       END AS latest_order
FROM latest AS l
LEFT JOIN sample_items AS i ON i.order_id = l.order_id
GROUP BY l.customer_id, l.order_id
ORDER BY l.customer_id;
