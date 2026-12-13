-- 第 06 章　子查询、WITH 与集合运算，把一个问题拆成几次查询
-- 在课程库的同一连接中按顺序执行。

-- 让内层查询交回一个数
SELECT round(avg(current_price_cents), 2) AS mean_catalog_cents
FROM public.skus;

SELECT s.id, s.sku_code, s.current_price_cents
FROM public.skus AS s
WHERE s.current_price_cents < (
    SELECT avg(current_price_cents) FROM public.skus
)
ORDER BY s.id;

-- 每种规格的最低下单价
SELECT order_id, unit_price_cents
FROM public.order_items
WHERE sku_id = 101
ORDER BY order_id;

SELECT s.id AS sku_id, s.current_price_cents,
       (SELECT min(i.unit_price_cents)
        FROM public.order_items AS i
        WHERE i.sku_id = s.id) AS lowest_ordered_cents
FROM public.skus AS s
ORDER BY s.id;

SELECT (SELECT unit_price_cents FROM public.order_items
        WHERE order_id = 1001 AND sku_id = 103) AS missing_price,
       (SELECT count(*) FROM public.order_items
        WHERE order_id = 1001 AND sku_id = 103) AS line_count;

-- 只判断有没有，保留外层原有的行
SELECT s.id, s.sku_code
FROM public.skus AS s
WHERE EXISTS (
    SELECT 1
    FROM public.order_items AS i
    WHERE i.sku_id = s.id
      AND i.unit_price_cents < s.current_price_cents
)
ORDER BY s.id;

-- NOT IN 遇到一个空单号，为什么漏掉两张订单
SELECT o.id,
       o.id NOT IN (
           SELECT m.order_id FROM public.stock_movements AS m WHERE m.delta > 0
       ) AS absent_from_list,
       NOT EXISTS (
           SELECT 1 FROM public.stock_movements AS m
           WHERE m.delta > 0 AND m.order_id = o.id
       ) AS no_return
FROM public.orders AS o
ORDER BY o.id;

-- 用 WITH 检查“已付最低价”从哪来
WITH paid_lines AS (
    SELECT i.order_id, i.sku_id, i.quantity, i.unit_price_cents
    FROM public.order_items AS i
    JOIN public.orders AS o ON o.id = i.order_id
    WHERE o.status = 'paid'
), paid_by_sku AS (
    SELECT sku_id, sum(quantity) AS paid_units, min(unit_price_cents) AS low_cents
    FROM paid_lines
    GROUP BY sku_id
)
SELECT s.id AS sku_id, s.current_price_cents, coalesce(p.paid_units, 0) AS paid_units,
       p.low_cents, s.current_price_cents - p.low_cents AS gap_cents
FROM public.skus AS s
LEFT JOIN paid_by_sku AS p ON p.sku_id = s.id
ORDER BY s.id;

-- 两份拣货清单，差了哪种货、几件货
WITH expected(sku_id) AS (VALUES (101), (101), (101), (102)),
     scanned(sku_id) AS (VALUES (101), (101), (103))
SELECT sku_id FROM expected
EXCEPT ALL
SELECT sku_id FROM scanned
ORDER BY sku_id;

WITH expected(sku_id) AS (VALUES (101), (101), (101), (102)),
     scanned(sku_id) AS (VALUES (101), (101), (103)),
     either_list AS (
         SELECT sku_id FROM expected UNION SELECT sku_id FROM scanned
     ), both_lists AS (
         SELECT sku_id FROM expected INTERSECT SELECT sku_id FROM scanned
     )
SELECT sku_id, 'both' AS list_name FROM both_lists
UNION ALL
SELECT sku_id, 'either' AS list_name FROM either_list
ORDER BY sku_id, list_name;

-- 练习一　哪些规格有过订单、且每次都按当前标价下单
SELECT s.id, s.sku_code
FROM public.skus AS s
WHERE EXISTS (
    SELECT 1 FROM public.order_items AS i WHERE i.sku_id = s.id
)
AND NOT EXISTS (
    SELECT 1 FROM public.order_items AS i
    WHERE i.sku_id = s.id AND i.unit_price_cents <> s.current_price_cents
)
ORDER BY s.id;

-- 练习二　按订单和规格交付占用未释放的组合
SELECT order_id, sku_id
FROM public.stock_movements
WHERE reason = 'reserve'
EXCEPT
SELECT order_id, sku_id
FROM public.stock_movements
WHERE reason = 'release'
ORDER BY order_id, sku_id;
