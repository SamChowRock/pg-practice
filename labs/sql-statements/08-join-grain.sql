-- 第 08 章　多张明细表怎样连出可信的金额
-- 在课程库的同一连接中按顺序执行。

-- 从三份原始记录手算一张收据
SELECT id, status, total_cents
FROM public.orders
WHERE id IN (1001, 1002, 1003)
ORDER BY id;

SELECT order_id, sku_id, quantity, unit_price_cents,
       quantity::numeric * unit_price_cents AS line_cents
FROM public.order_items
WHERE order_id IN (1001, 1002, 1003)
ORDER BY order_id, sku_id;

SELECT order_id, provider, provider_ref, provider_status, amount_cents,
       applied_at IS NOT NULL AS applied
FROM public.payment_attempts
WHERE order_id IN (1001, 1002, 1003)
ORDER BY order_id, provider, provider_ref;

-- 商品合计怎样多出了两百元
SELECT o.id AS order_id, COUNT(*) AS joined_rows,
       SUM(i.quantity::numeric * i.unit_price_cents) AS item_cents,
       COUNT(p.id) AS attempts, COUNT(p.applied_at) AS applied_count,
       SUM(p.amount_cents) FILTER (WHERE p.applied_at IS NOT NULL) AS applied_cents
FROM public.orders AS o
LEFT JOIN public.order_items AS i ON i.order_id = o.id
LEFT JOIN public.payment_attempts AS p ON p.order_id = o.id
WHERE o.id IN (1001, 1002, 1003)
GROUP BY o.id
ORDER BY o.id;

-- 在网格里找出哪一步放大了行数
SELECT i.sku_id, i.quantity, i.unit_price_cents, p.provider_ref, p.provider_status
FROM public.order_items AS i
JOIN public.payment_attempts AS p ON p.order_id = i.order_id
WHERE i.order_id = 1001
ORDER BY i.sku_id, p.provider, p.provider_ref;

-- 加上 DISTINCT，为什么还能少算一条明细
WITH trial_items(order_id, sku_id, line_cents) AS (
    VALUES (1001, 101, 6000), (1001, 102, 4000), (1001, 103, 4000)
)
SELECT COUNT(*) AS pairs, SUM(i.line_cents) AS plain_sum,
       SUM(DISTINCT i.line_cents) AS distinct_sum,
       COUNT(DISTINCT p.id) AS distinct_attempts
FROM trial_items AS i
JOIN public.payment_attempts AS p ON p.order_id = i.order_id;

-- 先分别按订单汇总，再连接两份结果
WITH chosen_orders AS (
    SELECT id, total_cents
    FROM public.orders
    WHERE id IN (1001, 1002, 1003)
), item_totals AS (
    SELECT i.order_id, COUNT(*) AS item_lines,
           SUM(i.quantity::numeric * i.unit_price_cents) AS item_cents
    FROM public.order_items AS i
    JOIN chosen_orders AS o ON o.id = i.order_id
    GROUP BY i.order_id
), payment_totals AS (
    SELECT p.order_id, COUNT(*) AS attempts, COUNT(p.applied_at) AS applied_count,
           SUM(p.amount_cents) FILTER (WHERE p.applied_at IS NOT NULL) AS applied_cents
    FROM public.payment_attempts AS p
    JOIN chosen_orders AS o ON o.id = p.order_id
    GROUP BY p.order_id
)
SELECT o.id AS order_id, o.total_cents AS header_cents,
       COALESCE(i.item_lines, 0) AS item_lines, i.item_cents,
       COALESCE(p.attempts, 0) AS attempts,
       COALESCE(p.applied_count, 0) AS applied_count,
       COALESCE(p.applied_cents, 0) AS applied_cents
FROM chosen_orders AS o
LEFT JOIN item_totals AS i ON i.order_id = o.id
LEFT JOIN payment_totals AS p ON p.order_id = o.id
ORDER BY o.id;

-- 用一条差异查询找出缺明细的订单
WITH amounts AS (
    SELECT o.id AS order_id, o.total_cents AS header_cents,
           COUNT(i.sku_id) AS item_lines,
           SUM(i.quantity::numeric * i.unit_price_cents) AS item_cents
    FROM public.orders AS o
    LEFT JOIN public.order_items AS i ON i.order_id = o.id
    WHERE o.id IN (1001, 1002, 1003)
    GROUP BY o.id, o.total_cents
)
SELECT order_id, header_cents, item_lines, item_cents
FROM amounts
WHERE item_lines = 0 OR item_cents <> header_cents
ORDER BY order_id;

-- 一张订单确实属于多个营销渠道时
WITH order_channels(order_id, channel_id) AS (
    VALUES (1001, 10), (1001, 20), (1001, 30), (1002, 10)
)
SELECT COALESCE(c.channel_id, 0) AS channel_id,
       COUNT(*) AS covered_orders, SUM(o.total_cents) AS covered_cents
FROM public.orders AS o
LEFT JOIN order_channels AS c ON c.order_id = o.id
WHERE o.id IN (1001, 1002, 1003)
GROUP BY COALESCE(c.channel_id, 0)
ORDER BY channel_id;

-- 要让渠道金额加回 17500 分，余下的一分给谁
WITH order_channels(order_id, channel_id) AS (
    VALUES (1001, 10), (1001, 20), (1001, 30), (1002, 10)
), members AS (
    SELECT o.id AS order_id, COALESCE(c.channel_id, 0) AS channel_id, o.total_cents
    FROM public.orders AS o
    LEFT JOIN order_channels AS c ON c.order_id = o.id
    WHERE o.id IN (1001, 1002, 1003)
), basis AS (
    SELECT order_id, COUNT(*) AS channel_count, MIN(channel_id) AS first_channel
    FROM members
    GROUP BY order_id
)
SELECT m.order_id, m.channel_id,
       m.total_cents / b.channel_count
       + CASE WHEN m.channel_id = b.first_channel THEN m.total_cents % b.channel_count
              ELSE 0 END AS share_cents
FROM members AS m
JOIN basis AS b ON b.order_id = m.order_id
ORDER BY m.order_id, m.channel_id;

-- 练习一　分清零元收据、缺明细和金额差错
WITH receipts(order_id, header_cents) AS (
    VALUES (71, 0), (72, 0), (73, 800)
), items(order_id, sku_id, line_cents) AS (
    VALUES (72, 101, 0), (73, 101, 500), (73, 102, 200)
)
SELECT r.order_id, COUNT(i.sku_id) AS item_lines, SUM(i.line_cents) AS item_cents,
       r.header_cents - SUM(i.line_cents) AS difference_cents
FROM receipts AS r
LEFT JOIN items AS i ON i.order_id = r.order_id
GROUP BY r.order_id, r.header_cents
ORDER BY r.order_id;

-- 练习二　一次重投与两笔同额成功交易
WITH succeeded(provider, provider_ref, amount_cents, applied) AS (
    VALUES ('demo', 'tx-03', 10000, true), ('demo', 'tx-04', 10000, false)
), deliveries(delivery_id, provider, provider_ref) AS (
    VALUES (1, 'demo', 'tx-03'), (2, 'demo', 'tx-03'), (3, 'demo', 'tx-04')
), delivery_counts AS (
    SELECT provider, provider_ref, COUNT(*) AS deliveries
    FROM deliveries
    GROUP BY provider, provider_ref
)
SELECT COALESCE(SUM(d.deliveries), 0) AS deliveries, COUNT(*) AS transactions,
       SUM(s.amount_cents) AS channel_cents,
       COALESCE(SUM(s.amount_cents) FILTER (WHERE s.applied), 0) AS applied_cents
FROM succeeded AS s
LEFT JOIN delivery_counts AS d
  ON d.provider = s.provider AND d.provider_ref = s.provider_ref;

-- 练习三　搜索或直播覆盖的订单，只计一次原金额
WITH receipts(order_id, cents) AS (
    VALUES (81, 10000), (82, 3500), (83, 3500)
), visits(visit_id, order_id, channel_id) AS (
    VALUES (1, 81, 10), (2, 81, 10), (3, 81, 20), (4, 82, 10), (5, 83, 20)
)
SELECT COUNT(*) AS covered_orders, SUM(r.cents) AS covered_cents
FROM receipts AS r
WHERE EXISTS (
    SELECT 1 FROM visits AS v
    WHERE v.order_id = r.order_id AND v.channel_id IN (10, 20)
);
