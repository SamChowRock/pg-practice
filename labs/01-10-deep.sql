-- 在项目根目录 source scripts/env.sh 后运行 psql -X -f labs/01-10-deep.sql。
-- 使用初始的三张订单。永久表只读，提货和盘点数据只在当前连接的临时表中存在。
\set ON_ERROR_STOP on
\pset null '〔空〕'
SET TIME ZONE 'Asia/Shanghai';

\echo 20　同一笔记录的两个时区

SELECT current_database() AS database_name, current_user AS login_role,
       current_setting('server_version') AS postgres_version,
       (SELECT count(*) FROM public.orders) AS sample_orders;

-- 给双连接核对服务、进程和样本状态。
SELECT inet_server_addr() AS host, inet_server_port() AS port,
       current_database() AS db, current_user AS login,
       pg_backend_pid() AS session_id, current_setting('TimeZone') AS zone,
       (SELECT status FROM public.orders WHERE id = 1002) AS order_status;

SELECT pg_backend_pid() AS session_id, current_setting('TimeZone') AS zone,
       to_char(TIMESTAMPTZ '2026-03-02 00:15+08', 'YYYY-MM-DD HH24:MI') AS clock_time;

SET TIME ZONE 'UTC';

SELECT pg_backend_pid() AS session_id, current_setting('TimeZone') AS zone,
       to_char(TIMESTAMPTZ '2026-03-02 00:15+08', 'YYYY-MM-DD HH24:MI') AS clock_time;

SET TIME ZONE 'Asia/Shanghai';

SELECT current_database(), inet_server_port(),
       to_regclass('public.orders') IS NOT NULL AS has_orders;

\echo 21　读出空字符串、默认折扣与复合键

CREATE TEMP TABLE pickup (
    id integer PRIMARY KEY,
    ticket text NOT NULL UNIQUE,
    confirmed boolean NOT NULL DEFAULT false,
    business_day date NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TEMP TABLE pickup_line (
    pickup_id integer REFERENCES pickup(id),
    line_no integer,
    quantity integer NOT NULL CHECK (quantity > 0),
    discount_rate numeric(5,4) NOT NULL DEFAULT 0
        CHECK (discount_rate BETWEEN 0 AND 1),
    PRIMARY KEY (pickup_id, line_no)
);
ALTER TABLE pickup ADD COLUMN note text;
INSERT INTO pickup (id, ticket, business_day)
VALUES (1, 'P-01', DATE '2026-03-01');
INSERT INTO pickup_line (pickup_id, line_no, quantity) VALUES (1,1,2);
SELECT ticket, confirmed, business_day, note IS NULL AS no_note FROM pickup;

SELECT 0.12345::numeric(5,4) AS stored_rate,
       (TIMESTAMPTZ '2026-03-01 00:15+08' AT TIME ZONE 'Asia/Shanghai')::date AS sh_day,
       (TIMESTAMPTZ '2026-03-01 00:15+08' AT TIME ZONE 'UTC')::date AS utc_day;

SELECT pickup_id, line_no, quantity, discount_rate
FROM pickup_line ORDER BY pickup_id, line_no;

INSERT INTO pickup (id, ticket, business_day, note)
VALUES (2, 'P-02', DATE '2026-03-01', '');
SELECT ticket, note IS NULL AS missing, length(note) AS characters
FROM pickup ORDER BY id;

INSERT INTO pickup_line (pickup_id, line_no, quantity, discount_rate)
VALUES (1, 2, 3, 0.125), (2, 2, 1, DEFAULT);
SELECT pickup_id, line_no, quantity, discount_rate
FROM pickup_line ORDER BY pickup_id, line_no;

\echo 22　从原始订单到付款入口

SELECT id, customer_id, status, total_cents
FROM public.orders
ORDER BY id;

SELECT id, customer_id = 1 AS is_lin,
       status = 'pending_payment' AS is_pending,
       customer_id = 1 AND status = 'pending_payment' AS keep,
       status = 'cancelled' AS is_cancelled
FROM public.orders ORDER BY id;

-- 未加括号会多选客户 2 的取消单。
SELECT id FROM public.orders
WHERE customer_id = 1 AND status = 'pending_payment' OR status = 'cancelled'
ORDER BY id;
SELECT id FROM public.orders
WHERE customer_id = 1 AND (status = 'pending_payment' OR status = 'cancelled')
ORDER BY id;

SELECT label, p AND q AS both, p OR q AS either, NOT q AS reverse_q
FROM (VALUES (1, true,  NULL::boolean),
             (2, false, NULL::boolean),
             (3, false, true)) AS sample(label,p,q)
ORDER BY label;

-- 与第 22 章截图同样按订单号排序，比较两个布尔值。
SELECT id, status, paid_at, paid_at IS NULL AS no_paid_time,
       status = 'pending_payment' AS pending
FROM public.orders WHERE id IN (1001, 1002, 1003) ORDER BY id;

SELECT id,
       CASE WHEN status = 'cancelled' THEN '订单已取消'
            WHEN status = 'pending_payment' THEN '可继续支付'
            WHEN status = 'paid' THEN '查看收据'
       END AS action_label
FROM public.orders ORDER BY id;

SELECT code, code LIKE 'A_B' AS one_character,
       code LIKE 'A!_B' ESCAPE '!' AS printed_underscore
FROM (VALUES ('A_B'), ('AXB'), ('AB'), ('AXXB')) AS tags(code)
ORDER BY code;

SELECT id FROM public.orders ORDER BY paid_at DESC NULLS LAST, id DESC;
SELECT id FROM public.orders ORDER BY paid_at DESC, id DESC;

SELECT id, total_cents FROM public.orders
WHERE customer_id = 1 AND total_cents >= 3500 AND status = 'pending_payment'
ORDER BY total_cents DESC, id ASC;

\echo 23　一次库存转移更新了零行

-- 从正文成功提交后的六件与一件起步。
CREATE TEMP TABLE recount (
    slot integer PRIMARY KEY,
    qty integer NOT NULL CHECK (qty >= 0)
);
INSERT INTO recount (slot, qty) VALUES (1,6), (2,1);

BEGIN;
UPDATE recount SET qty = qty + 2 WHERE slot = 1 RETURNING slot, qty;
UPDATE recount SET qty = qty - 2
WHERE slot = 2 AND qty >= 2 RETURNING slot, qty;
SELECT slot, qty FROM recount ORDER BY slot;
ROLLBACK;
SELECT slot, qty FROM recount ORDER BY slot;

BEGIN;
SAVEPOINT before_edit;
UPDATE recount SET qty = qty + 10 WHERE slot = 1 RETURNING slot, qty;
ROLLBACK TO before_edit;
SELECT slot, qty FROM recount ORDER BY slot;
UPDATE recount SET qty = qty + 1 WHERE slot = 1;
UPDATE recount SET qty = qty - 1 WHERE slot = 2;
SELECT slot, qty FROM recount ORDER BY slot;
ROLLBACK;

\echo 24　每笔占用该配哪条明细

SELECT c.id AS customer_id, o.customer_id AS buyer_on_order, o.id AS order_id
FROM public.customers AS c
JOIN public.orders AS o ON o.customer_id = c.id
ORDER BY c.id, o.id;

-- 客服要一人一行，保留无订单和只有取消单的人。
SELECT c.id, c.display_name, count(o.id) AS all_orders,
       count(o.id) FILTER (WHERE o.status = 'paid') AS paid_orders
FROM public.customers c
LEFT JOIN public.orders o ON o.customer_id = c.id
GROUP BY c.id, c.display_name ORDER BY c.id;

-- 先只看订单号，会得到两对跨规格的错配。
SELECT i.sku_id AS sold_sku, i.quantity, m.sku_id AS moved_sku, m.delta
FROM public.order_items AS i
JOIN public.stock_movements AS m
  ON m.order_id = i.order_id
WHERE i.order_id = 1001 AND m.reason = 'reserve'
ORDER BY i.sku_id, m.sku_id;

-- 连上明细的完整键后，每行对应本规格的占用。
SELECT i.sku_id AS sold_sku, i.quantity, m.sku_id AS moved_sku, m.delta
FROM public.order_items AS i
JOIN public.stock_movements AS m
  ON m.order_id = i.order_id AND m.sku_id = i.sku_id
WHERE i.order_id = 1001 AND m.reason = 'reserve'
ORDER BY i.sku_id, m.sku_id;

\echo 25　换分母、补零收入日

-- 事务起点固定，实际读钟时刻随语句前进。
BEGIN;
SELECT now() AS transaction_start, clock_timestamp() AS observed_at;
SELECT now() AS transaction_start, clock_timestamp() AS observed_at;
ROLLBACK;

SELECT round(avg(unit_price_cents), 2) AS mean_line_price,
       round(sum(quantity::numeric * unit_price_cents) / sum(quantity), 2) AS mean_unit_price
FROM public.order_items WHERE order_id = 1001;

SELECT count(*) AS attempts,
       count(*) FILTER (WHERE provider_status = 'failed') AS failed,
       round((count(*) FILTER (WHERE provider_status = 'failed'))::numeric
             / nullif(count(*), 0), 4) AS failure_ratio
FROM public.payment_attempts WHERE order_id = 1001;

-- 1002 没有支付尝试，观察分母为零时的失败率。
SELECT count(*) AS attempts,
       count(*) FILTER (WHERE provider_status = 'failed') AS failed,
       round((count(*) FILTER (WHERE provider_status = 'failed'))::numeric
             / nullif(count(*), 0), 4) AS failure_ratio
FROM public.payment_attempts WHERE order_id = 1002;

WITH days(day) AS (VALUES (DATE '2026-03-01'), (DATE '2026-03-02'))
SELECT d.day, count(p.applied_at) AS receipts,
       coalesce(sum(p.amount_cents), 0) AS received_cents
FROM days AS d
LEFT JOIN public.payment_attempts AS p
  ON (p.applied_at AT TIME ZONE 'Asia/Shanghai')::date = d.day
GROUP BY d.day ORDER BY d.day;

\echo 26　每人一格金额、两种否定与整行去重

SELECT c.id, c.display_name,
       (SELECT sum(o.total_cents)
        FROM public.orders AS o WHERE o.customer_id = c.id) AS booked_cents
FROM public.customers AS c ORDER BY c.id;

SELECT c.id, c.display_name FROM public.customers AS c
WHERE NOT EXISTS (
    SELECT 1 FROM public.orders AS o WHERE o.customer_id = c.id AND o.status = 'paid'
) ORDER BY c.id;
SELECT c.id, c.display_name FROM public.customers AS c
WHERE EXISTS (
    SELECT 1 FROM public.orders AS o WHERE o.customer_id = c.id AND o.status <> 'paid'
) ORDER BY c.id;

SELECT EXISTS (SELECT count(*) FROM public.orders WHERE customer_id = 3) AS has_count_row,
       EXISTS (SELECT 1 FROM public.orders WHERE customer_id = 3) AS has_order;

WITH a(id) AS (VALUES (1),(1),(2)), b(id) AS (VALUES (2),(3))
SELECT id, 'A' AS channel FROM a
UNION
SELECT id, 'B' AS channel FROM b
ORDER BY id, channel;

-- 三行都在，入账合计也相同，但 1002 重复、1003 缺失。
WITH submitted(id) AS (VALUES (1001),(1002),(1002)),
missing AS (
    SELECT id FROM public.orders EXCEPT ALL SELECT id FROM submitted
), extra AS (
    SELECT id FROM submitted EXCEPT ALL SELECT id FROM public.orders
)
SELECT 'missing' AS issue, id FROM missing
UNION ALL
SELECT 'extra', id FROM extra
ORDER BY id;

\echo 27　用同一瞬间和缺失日期检验窗口

SELECT customer_id, id, total_cents,
       sum(total_cents) OVER (PARTITION BY customer_id) AS customer_cents
FROM public.orders ORDER BY customer_id, id;

SELECT id,
       sum(total_cents) OVER (ORDER BY created_at) AS as_of_instant,
       sum(total_cents) OVER (ORDER BY created_at, id
         ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS through_order
FROM public.orders ORDER BY created_at, id;

WITH days AS (
    SELECT DATE '2026-03-01' + g.n AS day
    FROM generate_series(0, 3) AS g(n)
), receipts(day, cents) AS (
    VALUES (DATE '2026-03-01', 10000), (DATE '2026-03-03', 3000),
           (DATE '2026-03-04', 500)
), daily AS (
    SELECT d.day, coalesce(sum(r.cents), 0) AS cents
    FROM days AS d LEFT JOIN receipts AS r ON r.day = d.day
    GROUP BY d.day
)
SELECT day, cents,
       sum(cents) OVER (ORDER BY day
         ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS last_three_days
FROM daily ORDER BY day;

\echo 28　逐项比较游标并检查微秒精度

SELECT id,
       (created_at, id) < (TIMESTAMPTZ '2026-03-02 10:00+08', 1003) AS by_pair,
       created_at < TIMESTAMPTZ '2026-03-02 10:00+08'
         OR (created_at = TIMESTAMPTZ '2026-03-02 10:00+08' AND id < 1003) AS by_parts
FROM public.orders ORDER BY created_at DESC, id DESC;

-- 分别核对客服和买家有没有下一页，再给买家展示商品。
SELECT id, created_at FROM public.orders
ORDER BY created_at DESC, id DESC LIMIT 3;

SELECT id, created_at FROM public.orders
WHERE customer_id = 1
ORDER BY created_at DESC, id DESC LIMIT 3;

WITH page AS (
    SELECT id,created_at FROM public.orders
    WHERE customer_id = 1
    ORDER BY created_at DESC,id DESC LIMIT 2
)
SELECT p.id,p.created_at,i.sku_id,i.quantity,i.unit_price_cents
FROM page p LEFT JOIN public.order_items i ON i.order_id = p.id
ORDER BY p.created_at DESC,p.id DESC,i.sku_id;

SELECT o.id, i.sku_id
FROM public.orders AS o JOIN public.order_items AS i ON i.order_id = o.id
ORDER BY o.created_at, o.id, i.sku_id LIMIT 2;

WITH tickets(id, placed_at) AS (VALUES
    (10, TIMESTAMPTZ '2026-03-02 10:00:00.000900+08'),
    ( 9, TIMESTAMPTZ '2026-03-02 10:00:00.000800+08'),
    ( 8, TIMESTAMPTZ '2026-03-02 10:00:00.000000+08')
)
SELECT id,
       (placed_at,id) < (TIMESTAMPTZ '2026-03-02 10:00:00.000900+08',10) AS after_exact,
       (placed_at,id) < (TIMESTAMPTZ '2026-03-02 10:00:00.000000+08',10) AS after_truncated
FROM tickets ORDER BY placed_at DESC, id DESC;

DROP TABLE pg_temp.pickup_line, pg_temp.pickup, pg_temp.recount;
