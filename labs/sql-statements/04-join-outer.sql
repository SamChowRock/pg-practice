-- 第 04 章　外连接与存在性，留下谁、排除谁
-- 在课程库的同一连接中按顺序执行。

-- 三个规格、四条明细，采购表为什么有五行
SELECT s.id AS sku_id, s.sku_code, i.order_id, i.quantity,
       i.quantity >= 2 AS large_line, i.order_id IS NULL AS missing_line
FROM public.skus AS s
LEFT JOIN public.order_items AS i
  ON i.sku_id = s.id AND i.order_id IN (1001, 1002, 1003)
WHERE s.id IN (101, 102, 103)
ORDER BY s.id, i.order_id;

-- 同一个件数门槛，三张名单各留下谁
SELECT s.id AS sku_id, i.order_id, i.quantity
FROM public.skus AS s
LEFT JOIN public.order_items AS i
  ON i.sku_id = s.id AND i.order_id IN (1001, 1002, 1003)
 AND i.quantity >= 2
WHERE s.id IN (101, 102, 103)
ORDER BY s.id, i.order_id;

SELECT s.id AS sku_id, i.order_id, i.quantity
FROM public.skus AS s
LEFT JOIN public.order_items AS i
  ON i.sku_id = s.id AND i.order_id IN (1001, 1002, 1003)
WHERE s.id IN (101, 102, 103) AND i.quantity >= 2
ORDER BY s.id, i.order_id;

SELECT s.id AS sku_id, i.order_id, i.quantity
FROM public.skus AS s
LEFT JOIN public.order_items AS i
  ON i.sku_id = s.id AND i.order_id IN (1001, 1002, 1003)
WHERE s.id IN (101, 102, 103)
  AND (i.quantity >= 2 OR i.order_id IS NULL)
ORDER BY s.id, i.order_id;

-- 规格已经保留下来，再连订单表还会丢吗
SELECT s.id AS sku_id, i.order_id, o.status
FROM public.skus AS s
LEFT JOIN public.order_items AS i
  ON i.sku_id = s.id AND i.order_id IN (1001, 1002, 1003)
 AND i.quantity >= 2
JOIN public.orders AS o ON o.id = i.order_id
WHERE s.id IN (101, 102, 103)
ORDER BY s.id, i.order_id;

SELECT s.id AS sku_id, i.order_id, o.status
FROM public.skus AS s
LEFT JOIN public.order_items AS i
  ON i.sku_id = s.id AND i.order_id IN (1001, 1002, 1003)
 AND i.quantity >= 2
LEFT JOIN public.orders AS o ON o.id = i.order_id
WHERE s.id IN (101, 102, 103)
ORDER BY s.id, i.order_id;

-- B 只在账面，C 只在货架，盘点表从哪边出发
WITH book(code, qty) AS (VALUES ('A', 4), ('B', 2)),
     shelf(code, qty) AS (VALUES ('A', 3), ('C', 1))
SELECT s.code, b.qty AS book_qty, s.qty AS shelf_qty
FROM book AS b
RIGHT JOIN shelf AS s ON s.code = b.code
ORDER BY s.code;

WITH book(code, qty) AS (VALUES ('A', 4), ('B', 2)),
     shelf(code, qty) AS (VALUES ('A', 3), ('C', 1))
SELECT COALESCE(b.code, s.code) AS code,
       b.qty AS book_qty, s.qty AS shelf_qty
FROM book AS b
FULL JOIN shelf AS s ON s.code = b.code
ORDER BY code;

-- 支付记录本来就能有空格，怎样辨认补出的行
SELECT o.id AS order_id, p.provider_ref,
       p.applied_at IS NULL AS no_posting_time,
       p.id IS NULL AS missing_attempt
FROM public.orders AS o
LEFT JOIN public.payment_attempts AS p ON p.order_id = o.id
WHERE o.id IN (1001, 1002, 1003)
ORDER BY o.id, p.provider_ref;

SELECT o.id AS order_id, o.status, p.provider_ref, p.amount_cents
FROM public.orders AS o
LEFT JOIN public.payment_attempts AS p
  ON p.order_id = o.id AND p.applied_at IS NOT NULL
WHERE o.id IN (1001, 1002, 1003)
ORDER BY o.id;

-- 只为发生过失败的订单开一个档
SELECT o.id AS order_id, p.provider_ref
FROM public.orders AS o
JOIN public.payment_attempts AS p
  ON p.order_id = o.id AND p.provider_status = 'failed'
WHERE o.id IN (1001, 1002, 1003)
ORDER BY o.id, p.provider_ref;

SELECT o.id
FROM public.orders AS o
WHERE o.id IN (1001, 1002, 1003)
  AND EXISTS (
      SELECT 1 FROM public.payment_attempts AS p
      WHERE p.order_id = o.id AND p.provider_status = 'failed'
  )
ORDER BY o.id;

SELECT o.id
FROM public.orders AS o
WHERE o.id IN (1001, 1002, 1003)
  AND NOT EXISTS (
      SELECT 1 FROM public.payment_attempts AS p
      WHERE p.order_id = o.id AND p.provider_status = 'failed'
  )
ORDER BY o.id;

-- 排除表夹着一个空订单号，NOT IN 会怎样
WITH blocked(order_id) AS (VALUES (1001), (NULL::integer))
SELECT o.id,
       o.id NOT IN (SELECT b.order_id FROM blocked AS b) AS outside_list,
       NOT EXISTS (SELECT 1 FROM blocked AS b WHERE b.order_id = o.id) AS no_known_hit
FROM public.orders AS o
WHERE o.id IN (1001, 1002, 1003)
ORDER BY o.id;

WITH blocked(order_id) AS (VALUES (1001), (NULL::integer))
SELECT o.id
FROM public.orders AS o
WHERE o.id IN (1001, 1002, 1003)
  AND o.id NOT IN (SELECT b.order_id FROM blocked AS b)
ORDER BY o.id;

-- 练习　找出漏记的流水与盘点差异
SELECT i.order_id, i.sku_id, i.quantity, m.delta,
       i.quantity + m.delta AS difference_qty
FROM public.order_items AS i
LEFT JOIN public.stock_movements AS m
  ON m.order_id = i.order_id AND m.sku_id = i.sku_id AND m.reason = 'reserve'
WHERE i.order_id IN (1001, 1002, 1003)
ORDER BY i.order_id, i.sku_id;

SELECT r.order_id, r.sku_id, -r.delta AS reserved_units
FROM public.stock_movements AS r
WHERE r.reason = 'reserve' AND r.order_id IN (1001, 1002, 1003)
  AND NOT EXISTS (
      SELECT 1 FROM public.stock_movements AS x
      WHERE x.order_id = r.order_id AND x.sku_id = r.sku_id
        AND x.reason = 'release'
  )
ORDER BY r.order_id, r.sku_id;

WITH book(code, qty) AS (VALUES ('A', 4), ('B', 0), ('D', 2)),
     shelf(code, qty) AS (VALUES ('A', 4), ('C', 0), ('D', 1))
SELECT COALESCE(b.code, s.code) AS code, b.qty AS book_qty, s.qty AS shelf_qty,
       CASE WHEN b.code IS NULL THEN '仅货架'
            WHEN s.code IS NULL THEN '仅账面'
            ELSE '数量不同'
       END AS reason
FROM book AS b
FULL JOIN shelf AS s ON s.code = b.code
WHERE b.code IS NULL OR s.code IS NULL OR b.qty <> s.qty
ORDER BY code;
