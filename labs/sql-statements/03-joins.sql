-- 第 03 章　JOIN 怎样配对，从键到结果行
-- 在课程库的同一连接中按顺序执行。

-- 从两张表给每种规格印一张价签
SELECT s.id AS sku_id, s.sku_code, s.product_id,
       p.id AS matched_product_id, p.name
FROM public.skus AS s
JOIN public.products AS p ON p.id = s.product_id
WHERE s.id IN (101, 102, 103)
ORDER BY s.id;

SELECT s.id AS sku_id, p.id AS product_id
FROM public.skus AS s
JOIN public.products AS p ON p.id = s.id
WHERE s.id IN (101, 102, 103)
ORDER BY s.id;

-- CROSS JOIN 给两天的货架排六次盘点
SELECT d.day AS stock_day, s.sku_code
FROM (VALUES (DATE '2026-03-01'), (DATE '2026-03-02')) AS d(day)
CROSS JOIN public.skus AS s
WHERE s.id IN (101, 102, 103)
ORDER BY d.day, s.id;

-- 在十六个格子里找出四个匹配
SELECT q.ticket_no, q.sku_id AS requested_sku,
       b.bin_code, b.sku_id AS stocked_sku,
       q.sku_id = b.sku_id AS same_sku
FROM (VALUES (11, 101), (12, 101), (13, 102), (14, NULL::integer)) AS q(ticket_no, sku_id)
CROSS JOIN (VALUES ('A', 101), ('B', 101), ('C', 103), ('D', NULL::integer)) AS b(bin_code, sku_id)
ORDER BY q.ticket_no, b.bin_code;

SELECT q.ticket_no, b.bin_code, q.sku_id
FROM (VALUES (11, 101), (12, 101), (13, 102), (14, NULL::integer)) AS q(ticket_no, sku_id)
JOIN (VALUES ('A', 101), ('B', 101), ('C', 103), ('D', NULL::integer)) AS b(bin_code, sku_id)
  ON q.sku_id = b.sku_id
ORDER BY q.ticket_no, b.bin_code;

-- 商品、库存、订单明细各允许几条匹配
SELECT s.id AS sku_id, s.sku_code, v.available_qty
FROM public.skus AS s
JOIN public.inventory AS v ON v.sku_id = s.id
WHERE s.id IN (101, 102, 103)
ORDER BY s.id;

SELECT o.id AS order_id, s.id AS sku_id, s.sku_code, i.quantity
FROM public.orders AS o
JOIN public.order_items AS i ON i.order_id = o.id
JOIN public.skus AS s ON s.id = i.sku_id
WHERE o.id IN (1001, 1002, 1003)
ORDER BY o.id, s.id;

-- 两笔订单的咖啡豆，怎样找回各自的库存占用
SELECT i.order_id AS sold_on, m.order_id AS reserved_for,
       i.quantity, m.delta
FROM public.order_items AS i
JOIN public.stock_movements AS m
  ON m.sku_id = i.sku_id AND m.reason = 'reserve'
WHERE i.sku_id = 101 AND i.order_id IN (1001, 1002)
  AND m.order_id IN (1001, 1002)
ORDER BY i.order_id, m.order_id;

SELECT i.order_id, i.sku_id, i.quantity, m.delta,
       i.quantity + m.delta AS difference_qty
FROM public.order_items AS i
JOIN public.stock_movements AS m
  ON m.order_id = i.order_id AND m.sku_id = i.sku_id
 AND m.reason = 'reserve'
WHERE i.order_id IN (1001, 1002, 1003)
ORDER BY i.order_id, i.sku_id;

-- USING 写明用哪些同名列，NATURAL 会随输入改变
SELECT *
FROM (VALUES (51, 'open'), (52, 'open')) AS w(job_id, status)
JOIN (VALUES (51, 2), (52, 1)) AS p(job_id, boxes) USING (job_id)
ORDER BY w.job_id;

SELECT *
FROM (VALUES (51, 'open'), (52, 'open')) AS w(job_id, status)
NATURAL JOIN (VALUES (51, 2), (52, 1)) AS p(job_id, boxes)
ORDER BY w.job_id;

SELECT *
FROM (VALUES (51, 'open'), (52, 'open')) AS w(job_id, status)
NATURAL JOIN (VALUES (51, 2, 'packed'), (52, 1, 'open')) AS p(job_id, boxes, status)
ORDER BY w.job_id;

-- 练习　核对成交价、同单搭配和分箱
SELECT i.order_id, s.sku_code, i.quantity,
       i.unit_price_cents AS sold_cents, s.current_price_cents AS tag_cents,
       (s.current_price_cents - i.unit_price_cents) * i.quantity AS extra_cents
FROM public.order_items AS i
JOIN public.skus AS s ON s.id = i.sku_id
WHERE i.order_id IN (1001, 1002, 1003)
ORDER BY i.order_id, i.sku_id;

SELECT a.order_id, a.sku_id AS first_sku, b.sku_id AS second_sku
FROM public.order_items AS a
JOIN public.order_items AS b
  ON b.order_id = a.order_id AND a.sku_id < b.sku_id
WHERE a.order_id IN (1001, 1002, 1003)
ORDER BY a.order_id, a.sku_id, b.sku_id;

WITH tickets(shop_id, local_no) AS (VALUES (1, 7), (1, 8), (2, 7)),
     parcels(shop_id, local_no, parcel_no) AS (
         VALUES (1, 7, 'P11'), (1, 7, 'P12'), (2, 7, 'P21'), (2, 8, 'P22')
     )
SELECT t.shop_id AS order_shop, t.local_no, p.shop_id AS parcel_shop, p.parcel_no
FROM tickets AS t
JOIN parcels AS p ON p.shop_id = t.shop_id AND p.local_no = t.local_no
ORDER BY t.shop_id, t.local_no, p.parcel_no;
