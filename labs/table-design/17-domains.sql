-- 第 17 章　给运费、称重和交接时间选列
-- 在课程库的同一连接中按顺序执行。

-- 默认填零，为什么平均运费少了 1.42 元
BEGIN;
SET LOCAL search_path TO pg_temp, pg_catalog;
SET LOCAL TIME ZONE 'UTC';

CREATE TEMP TABLE td26_old_fee (
    dispatch_id integer PRIMARY KEY,
    method text NOT NULL,
    freight_cents integer NOT NULL DEFAULT 0
);
INSERT INTO td26_old_fee (dispatch_id, method) VALUES (41, 'courier'), (44, 'pickup');
INSERT INTO td26_old_fee VALUES (42, 'courier', 0), (43, 'courier', 850);

SELECT count(*) FILTER (WHERE freight_cents = 0) AS zero_rows,
       round(avg(freight_cents) FILTER (WHERE method = 'courier'), 2) AS courier_avg_cents
FROM td26_old_fee;

-- 先定最小计量单位，再算最大中间值
SELECT 12.995::numeric(8,2) AS stored_yuan,
       (1.250::numeric * 1000)::integer AS measured_g;

SELECT pg_typeof(1::integer * 1::integer) AS product_type,
       parcels::numeric * unit_cents AS batch_cents
FROM (VALUES (500000::integer, 5000::integer)) AS batch(parcels, unit_cents);

-- 哪些列合起来能区分待报价、包邮和自提
CREATE TEMP TABLE td26_dispatch (
    dispatch_id integer PRIMARY KEY,
    method text NOT NULL CHECK (method IN ('courier', 'pickup')),
    parcel_weight_g integer CHECK (parcel_weight_g BETWEEN 1 AND 30000),
    freight_cents integer CHECK (freight_cents BETWEEN 0 AND 200000),
    opened_at timestamptz NOT NULL,
    stage text NOT NULL DEFAULT 'ready' CHECK (stage IN ('ready', 'handed_over')),
    handed_over_at timestamptz,
    CONSTRAINT td26_pickup_fields CHECK (
        method <> 'pickup' OR (parcel_weight_g IS NULL AND freight_cents IS NULL)
    ),
    CONSTRAINT td26_handover_stamp CHECK (
        (stage = 'handed_over') = (handed_over_at IS NOT NULL)
    ),
    CONSTRAINT td26_event_order CHECK (handed_over_at >= opened_at),
    CONSTRAINT td26_courier_handover CHECK (
        method <> 'courier' OR stage <> 'handed_over'
        OR (parcel_weight_g IS NOT NULL AND freight_cents IS NOT NULL)
    )
);

INSERT INTO td26_dispatch (dispatch_id, method, opened_at)
VALUES (41, 'courier', TIMESTAMPTZ '2026-03-31 22:30+08');
INSERT INTO td26_dispatch
    (dispatch_id, method, parcel_weight_g, freight_cents, opened_at, stage, handed_over_at)
VALUES
    (42, 'courier', 1250, 0,   '2026-03-31 19:00+08', 'handed_over', '2026-04-01 00:10+08'),
    (43, 'courier',  750, 850, '2026-03-31 20:00+08', 'handed_over', '2026-03-31 23:58+08'),
    (44, 'pickup', NULL, NULL, '2026-04-01 07:00+08', 'handed_over', '2026-04-01 08:00+08');

SELECT dispatch_id, method, freight_cents,
       CASE WHEN method = 'pickup' THEN '自提无运费项'
            WHEN freight_cents IS NULL THEN '待报价'
            WHEN freight_cents = 0 THEN '已确认包邮'
            ELSE '已确认收费' END AS fee_meaning
FROM td26_dispatch ORDER BY dispatch_id;

SELECT count(freight_cents) AS priced, round(avg(freight_cents), 2) AS avg_cents
FROM td26_dispatch WHERE method = 'courier';

-- 凌晨 00:10 交接的包裹算哪一天
SELECT dispatch_id, handed_over_at,
       handed_over_at::date AS session_day,
       (handed_over_at AT TIME ZONE 'Asia/Shanghai')::date AS shop_day
FROM td26_dispatch
WHERE method = 'courier' AND handed_over_at IS NOT NULL
ORDER BY dispatch_id;

-- 一行允许长什么样，能否据此推回它的前一状态
SAVEPOINT before_rewind;
UPDATE td26_dispatch SET stage = 'ready', handed_over_at = NULL
WHERE dispatch_id = 42 RETURNING dispatch_id, stage, handed_over_at;
ROLLBACK TO SAVEPOINT before_rewind;
RELEASE SAVEPOINT before_rewind;

UPDATE td26_dispatch
SET stage = 'handed_over', handed_over_at = TIMESTAMPTZ '2026-04-01 09:00+08',
    parcel_weight_g = 950, freight_cents = 600
WHERE dispatch_id = 41 AND stage = 'ready'
RETURNING dispatch_id, stage, freight_cents;

UPDATE td26_dispatch
SET stage = 'handed_over', handed_over_at = TIMESTAMPTZ '2026-04-01 10:00+08',
    parcel_weight_g = 950, freight_cents = 600
WHERE dispatch_id = 41 AND stage = 'ready'
RETURNING dispatch_id, handed_over_at;

SELECT dispatch_id, handed_over_at AT TIME ZONE 'Asia/Shanghai' AS shop_handover
FROM td26_dispatch WHERE dispatch_id = 41;

-- 练习一　称两袋散装茶，应该收 5.00 元还是 5.01 元
CREATE TEMP TABLE td26_tea_bag (
    receipt_no integer,
    bag_no integer,
    net_weight_mg integer NOT NULL CHECK (
        net_weight_mg BETWEEN 100 AND 5000000 AND net_weight_mg % 100 = 0
    ),
    unit_cents_per_kg integer NOT NULL CHECK (unit_cents_per_kg >= 0),
    PRIMARY KEY (receipt_no, bag_no)
);
INSERT INTO td26_tea_bag VALUES (17, 1, 125500, 1995), (17, 2, 125500, 1995);

WITH amounts AS (
    SELECT receipt_no, net_weight_mg::numeric * unit_cents_per_kg / 1000000 AS exact_cents
    FROM td26_tea_bag
)
SELECT receipt_no, sum(round(exact_cents)) AS by_label_cents,
       round(sum(exact_cents)) AS combined_cents
FROM amounts GROUP BY receipt_no ORDER BY receipt_no;

-- 练习二　凌晨六点交班，周三早到的车算哪个班日
CREATE TEMP TABLE td26_unload (
    ticket text PRIMARY KEY,
    promised_day date NOT NULL,
    unloaded_at timestamptz,
    reported_at timestamptz,
    CHECK ((unloaded_at IS NULL) = (reported_at IS NULL)),
    CHECK (reported_at >= unloaded_at)
);
INSERT INTO td26_unload VALUES
    ('A', '2026-03-31', '2026-04-01 05:59:59+08', '2026-04-03 09:00+08'),
    ('B', '2026-03-31', '2026-04-01 06:00:00+08', '2026-04-01 08:00+08'),
    ('C', '2026-04-01', NULL, NULL);

WITH arrival AS (
    SELECT ticket, promised_day,
           ((unloaded_at AT TIME ZONE 'Asia/Shanghai') - interval '6 hours')::date AS shift_day,
           (reported_at AT TIME ZONE 'Asia/Shanghai')::date AS entry_day
    FROM td26_unload
)
SELECT ticket, promised_day, shift_day, entry_day, shift_day > promised_day AS late
FROM arrival ORDER BY ticket;

ROLLBACK;
