-- 第 02 章　WHERE 筛选记录，ORDER BY 和 LIMIT 选出前几行
-- 在课程库的同一连接中按顺序执行。

-- 从一张已知编号的订单开始
SELECT id, status, total_cents
FROM public.orders
WHERE id = 1002;

SELECT id, total_cents
FROM public.orders
WHERE id IN (1001, 1002, 1003)
  AND total_cents >= 4000
ORDER BY id;

-- 先在结果里看见真、假和未知
SELECT id, status = 'pending_payment' AS waiting,
       paid_at = NULL::timestamptz AS equal_to_null,
       paid_at IS NULL AS missing_time
FROM public.orders
WHERE id IN (1001, 1002, 1003)
ORDER BY id;

-- 一个 OR 放在哪里，会让 35 元的订单越过门槛
SELECT id, status, total_cents,
       status = 'pending_payment' OR status = 'paid' AND total_cents >= 4000 AS loose_rule,
       status IN ('pending_payment', 'paid') AND total_cents >= 4000 AS requested_rule
FROM public.orders
WHERE id IN (1001, 1002, 1003)
ORDER BY id;

SELECT v.id, v.id IN (2, NULL::integer) AS in_list,
       v.id NOT IN (2, NULL::integer) AS outside_list
FROM (VALUES (1), (2), (3)) AS v(id)
ORDER BY v.id;

-- LIKE 里一个下划线可以匹配哪些货号
SELECT t.code, t.code LIKE 'KIT_%' AS loose_match,
       t.code LIKE 'KIT!_%' ESCAPE '!' AS literal_prefix
FROM (VALUES (1, 'KIT_A'), (2, 'KIT1A'), (3, 'KIT_AB'),
             (4, 'KIT'), (5, 'PRE_KIT_A'), (6, 'KIT_')) AS t(n, code)
ORDER BY t.n;

-- 自然日从哪个瞬间开始，到哪个瞬间交给次日
SELECT id, created_at AT TIME ZONE 'Asia/Shanghai' AS shanghai_time
FROM public.orders
WHERE id IN (1001, 1002, 1003)
  AND created_at >= TIMESTAMPTZ '2026-03-02 00:00:00+08'
  AND created_at <  TIMESTAMPTZ '2026-03-03 00:00:00+08'
ORDER BY created_at, id;

SELECT t.label,
       t.at_time BETWEEN TIMESTAMPTZ '2026-03-02 00:00+08'
                     AND TIMESTAMPTZ '2026-03-03 00:00+08' AS through_next_midnight,
       t.at_time BETWEEN TIMESTAMPTZ '2026-03-02 00:00+08'
                     AND TIMESTAMPTZ '2026-03-02 23:59:59+08' AS through_last_second,
       t.at_time >= TIMESTAMPTZ '2026-03-02 00:00+08'
       AND t.at_time < TIMESTAMPTZ '2026-03-03 00:00+08' AS march_second
FROM (VALUES ('当天零点', TIMESTAMPTZ '2026-03-02 00:00:00+08'),
             ('临近午夜', TIMESTAMPTZ '2026-03-02 23:59:59.900+08'),
             ('次日零点', TIMESTAMPTZ '2026-03-03 00:00:00+08')) AS t(label, at_time)
ORDER BY t.at_time;

-- 两张单同一时刻创建，第一条由谁决定
SELECT id FROM public.orders
WHERE id IN (1001, 1002, 1003)
ORDER BY created_at DESC, id ASC
LIMIT 1;

SELECT id FROM public.orders
WHERE id IN (1001, 1002, 1003)
ORDER BY created_at DESC, id DESC
LIMIT 1;

SELECT id, paid_at IS NULL AS missing_time
FROM public.orders
WHERE id IN (1001, 1002, 1003)
ORDER BY paid_at DESC NULLS LAST, id DESC;

-- 业务题　给运营一张当天优先复查的订单
SELECT id AS order_id, status, total_cents
FROM public.orders
WHERE id IN (1001, 1002, 1003)
  AND created_at >= TIMESTAMPTZ '2026-03-02 00:00+08'
  AND created_at <  TIMESTAMPTZ '2026-03-03 00:00+08'
  AND status IN ('pending_payment', 'cancelled')
ORDER BY total_cents DESC, id DESC
LIMIT 1;

-- 练习　选出两笔占用和两张到期工单
SELECT order_id, sku_id, delta
FROM public.stock_movements
WHERE order_id IN (1001, 1002, 1003)
  AND reason = 'reserve'
  AND created_at >= TIMESTAMPTZ '2026-03-02 00:00+08'
  AND created_at <  TIMESTAMPTZ '2026-03-03 00:00+08'
ORDER BY created_at, id
LIMIT 2;

SELECT t.ticket_no, t.reply_by
FROM (VALUES (51, 'RET_1', DATE '2026-03-03'),
             (52, 'RET-2', DATE '2026-03-01'),
             (53, 'RET_3', NULL::date),
             (54, 'RET_4', DATE '2026-03-03'),
             (55, 'RET_5', DATE '2026-03-02')) AS t(ticket_no, label, reply_by)
WHERE t.label LIKE 'RET!_%' ESCAPE '!'
ORDER BY t.reply_by ASC NULLS LAST, t.ticket_no ASC
LIMIT 2;
