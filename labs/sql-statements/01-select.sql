-- 第 01 章　SELECT 从一个算式写到一份收据明细
-- 在课程库的同一连接中按顺序执行。

-- 先让一行查询返回一个格子
SELECT 2 * 3075 AS line_cents;

-- 在同一行显示商品、件数、单价和小计
SELECT 'SAMPLE-A' AS item_code,
       2 AS quantity,
       3075 AS unit_price_cents,
       2 * 3075 AS line_cents;

-- 让同一个算式分别处理两行
SELECT v.item_code, v.quantity, v.unit_price_cents,
       v.quantity * v.unit_price_cents AS line_cents
FROM (VALUES ('SAMPLE-A', 2, 3075),
             ('SAMPLE-B', 1, 4010)) AS v(item_code, quantity, unit_price_cents)
ORDER BY v.item_code;

-- 两个整数相除为什么会丢掉角分
SELECT 3075 / 100 AS whole_yuan,
       (3075 / 100)::numeric(8, 2) AS cast_after,
       round(3075::numeric / 100, 2) AS yuan;

SELECT sku_code, current_price_cents AS cents,
       ROUND(current_price_cents / 100.0, 2) AS yuan
FROM public.skus
WHERE id IN (101, 102, 103)
ORDER BY id;

-- 折扣是零和折扣还没填，收据各写什么
SELECT q.code, q.goods_cents - q.discount_cents AS due_cents,
       CASE WHEN q.discount_cents IS NULL THEN '待核券'
            WHEN q.discount_cents = 0 THEN '无优惠'
            ELSE '已抵扣'
       END AS discount_state
FROM (VALUES ('A', 6150, 150),
             ('B', 4010, 0),
             ('C', 2500, NULL::integer)) AS q(code, goods_cents, discount_cents)
ORDER BY q.code;

-- 只看规格和单价，怎样解释重复的结果行
SELECT sku_id, unit_price_cents
FROM public.order_items
WHERE order_id IN (1001, 1002, 1003)
ORDER BY sku_id, unit_price_cents;

SELECT DISTINCT sku_id, unit_price_cents
FROM public.order_items
WHERE order_id IN (1001, 1002, 1003)
ORDER BY sku_id, unit_price_cents;

-- 业务题　按订单导出可以复算的收据行
SELECT i.order_id AS receipt_no, i.sku_id, i.quantity,
       i.unit_price_cents AS sold_unit_cents,
       round(i.quantity::numeric * i.unit_price_cents / 100, 2) AS line_yuan
FROM public.order_items AS i
WHERE i.order_id IN (1001, 1002, 1003)
ORDER BY i.order_id, i.sku_id;

-- 练习　给三件装报价，导出待补金额
SELECT s.sku_code, s.current_price_cents * 3 + 40 AS box_price_cents
FROM public.skus AS s
WHERE s.id IN (101, 102, 103)
ORDER BY s.id;

SELECT t.request_no, round(t.cents::numeric / 100, 2) AS amount_yuan,
       CASE WHEN t.cents IS NULL THEN '待补'
            WHEN t.cents = 0 THEN '零金额'
            ELSE '有金额'
       END AS amount_state
FROM (VALUES (11, 3525), (12, NULL::integer),
             (13, 0), (14, 3525)) AS t(request_no, cents)
ORDER BY t.request_no;
