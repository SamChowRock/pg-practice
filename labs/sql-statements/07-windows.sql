-- 第 07 章　窗口函数，给每行加上名次、前值与累计数
-- 在课程库的同一连接中按顺序执行。

-- 从四条明细到四条带合计的明细
SELECT sku_id, order_id, -delta::bigint AS units
FROM public.stock_movements
WHERE reason = 'reserve'
ORDER BY sku_id, created_at, id;

SELECT sku_id, order_id, -delta::bigint AS units,
       sum(-delta::bigint) OVER () AS batch_units,
       sum(-delta::bigint) OVER (PARTITION BY sku_id) AS sku_units
FROM public.stock_movements
WHERE reason = 'reserve'
ORDER BY sku_id, created_at, id;

-- 同分工单要编流水号、排比赛名次，还是分优先级档
WITH tickets(aisle, ticket, priority) AS (
    VALUES ('A', 11, 90), ('A', 12, 80), ('A', 13, 80), ('A', 14, 70),
           ('B', 21, 90), ('B', 22, 90), ('B', 23, 70)
)
SELECT aisle, ticket, priority,
       row_number() OVER (PARTITION BY aisle ORDER BY priority DESC, ticket) AS seq,
       rank() OVER by_priority AS place,
       dense_rank() OVER by_priority AS tier
FROM tickets
WINDOW by_priority AS (PARTITION BY aisle ORDER BY priority DESC)
ORDER BY aisle, priority DESC, ticket;

-- 每个库区最多取两张，需要在哪一层过滤
WITH tickets(aisle, ticket, priority) AS (
    VALUES ('A', 11, 90), ('A', 12, 80), ('A', 13, 80), ('A', 14, 70),
           ('B', 21, 90), ('B', 22, 90), ('B', 23, 70)
), numbered AS (
    SELECT aisle, ticket,
           row_number() OVER (PARTITION BY aisle ORDER BY priority DESC, ticket) AS pick_no
    FROM tickets
)
SELECT aisle, ticket, pick_no
FROM numbered
WHERE pick_no <= 2
ORDER BY aisle, pick_no;

-- 同价的两张小票为什么一步跳到 600 分
SELECT ticket, cents,
       SUM(cents) OVER (ORDER BY cents) AS through_peers,
       SUM(cents) OVER (ORDER BY cents, ticket ROWS UNBOUNDED PRECEDING) AS through_ticket
FROM (VALUES (1, 300), (2, 300), (3, 500)) AS t(ticket, cents)
ORDER BY cents, ticket;

-- LAG 看上一笔，SUM 重建每次变动后的余额
SELECT sku_id, reason, order_id, delta,
       lag(delta) OVER history AS previous_change,
       sum(delta) OVER (history ROWS UNBOUNDED PRECEDING) AS balance_after
FROM public.stock_movements
WHERE sku_id IN (101, 102)
WINDOW history AS (PARTITION BY sku_id ORDER BY created_at, id)
ORDER BY sku_id, created_at, id;

WITH ledger AS (
    SELECT id, order_id, created_at, delta,
           sum(delta) OVER (PARTITION BY sku_id ORDER BY created_at, id
                            ROWS UNBOUNDED PRECEDING) AS balance_after
    FROM public.stock_movements
    WHERE sku_id = 101
)
SELECT order_id, delta, balance_after
FROM ledger
WHERE created_at >= TIMESTAMPTZ '2026-03-01 00:00+08'
  AND created_at < TIMESTAMPTZ '2026-04-01 00:00+08'
ORDER BY created_at, id;

-- 练习一　找出每种规格最高下单价对应的所有明细
WITH priced AS (
    SELECT sku_id, order_id, unit_price_cents,
           rank() OVER (PARTITION BY sku_id ORDER BY unit_price_cents DESC) AS price_rank
    FROM public.order_items
)
SELECT sku_id, order_id, unit_price_cents
FROM priced
WHERE price_rank = 1
ORDER BY sku_id, order_id;

-- 练习二　逐次记录工位耗时和最近两次的均值
WITH jobs(station, job_no, minutes) AS (
    VALUES (1, 1, 10), (1, 4, 14), (1, 9, 8), (2, 2, 20), (2, 7, 16)
)
SELECT station, job_no, minutes,
       minutes - lag(minutes) OVER step AS change_minutes,
       round(avg(minutes) OVER (step ROWS BETWEEN 1 PRECEDING AND CURRENT ROW), 1) AS mean_two
FROM jobs
WINDOW step AS (PARTITION BY station ORDER BY job_no)
ORDER BY station, job_no;
