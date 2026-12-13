-- 第 15 章　同一款商品再次上架，哪个编号该沿用
-- 在课程库的同一连接中按顺序执行。

-- 为什么重复档案也能拿到新编号
BEGIN;
SET LOCAL search_path TO pg_temp, pg_catalog;
SET LOCAL TIME ZONE 'Asia/Shanghai';

CREATE TEMP TABLE td24_naive (
    listing_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    shop_code text NOT NULL, sku_id integer NOT NULL, store_code text NOT NULL
) ON COMMIT DROP;

INSERT INTO td24_naive (shop_code, sku_id, store_code)
VALUES ('N', 101, 'B07'), ('N', 101, 'B07'), ('S', 101, 'B07');

SELECT shop_code, sku_id, store_code, array_agg(listing_id ORDER BY listing_id) AS ids
FROM td24_naive GROUP BY shop_code, sku_id, store_code ORDER BY shop_code;

-- 给长期引用选主键，给店员的两种查法定唯一范围
CREATE TEMP TABLE td24_sku (
    sku_id integer PRIMARY KEY, name text NOT NULL
) ON COMMIT DROP;
INSERT INTO td24_sku VALUES (101, '咖啡豆'), (102, '手冲滤纸'), (103, '搪瓷杯');

CREATE TEMP TABLE td24_listing (
    listing_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    shop_code text NOT NULL,
    sku_id integer NOT NULL REFERENCES td24_sku (sku_id),
    store_code text NOT NULL,
    CONSTRAINT td24_shop_sku UNIQUE (shop_code, sku_id),
    CONSTRAINT td24_shop_code UNIQUE (shop_code, store_code)
) ON COMMIT DROP;

INSERT INTO td24_listing (shop_code, sku_id, store_code)
VALUES ('N', 101, 'B07'), ('S', 101, 'B07'), ('N', 102, 'F01');

SELECT listing_id, shop_code, sku_id, store_code FROM td24_listing ORDER BY listing_id;

INSERT INTO td24_listing (shop_code, sku_id, store_code) VALUES ('N', 101, 'NEW-7')
ON CONFLICT ON CONSTRAINT td24_shop_sku DO NOTHING RETURNING listing_id;

INSERT INTO td24_listing (shop_code, sku_id, store_code) VALUES ('N', 103, 'B07')
ON CONFLICT ON CONSTRAINT td24_shop_code DO NOTHING RETURNING listing_id;

-- 一份档案可以开卖多次，同时能有几轮在售
CREATE TEMP TABLE td24_null_probe (
    listing_id integer NOT NULL, closed_at timestamptz,
    UNIQUE (listing_id, closed_at)
) ON COMMIT DROP;
INSERT INTO td24_null_probe VALUES (1, NULL), (1, NULL);
SELECT listing_id, count(*) AS open_rounds FROM td24_null_probe
WHERE closed_at IS NULL GROUP BY listing_id;

CREATE TEMP TABLE td24_period (
    period_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    listing_id integer NOT NULL REFERENCES td24_listing (listing_id),
    opened_at timestamptz NOT NULL,
    closed_at timestamptz,
    opening_cents integer NOT NULL CHECK (opening_cents > 0),
    CHECK (closed_at > opened_at)
) ON COMMIT DROP;

CREATE UNIQUE INDEX td24_one_open ON td24_period (listing_id) WHERE closed_at IS NULL;

INSERT INTO td24_period (listing_id, opened_at, opening_cents)
SELECT listing_id, TIMESTAMPTZ '2026-03-01 09:00+08', 3000 FROM td24_listing
WHERE shop_code = 'N' AND sku_id = 101;

UPDATE td24_period SET closed_at = TIMESTAMPTZ '2026-03-03 17:00+08'
WHERE listing_id = (SELECT listing_id FROM td24_listing WHERE shop_code = 'N' AND sku_id = 101)
  AND closed_at IS NULL;

UPDATE td24_listing SET store_code = 'BEAN-N' WHERE shop_code = 'N' AND sku_id = 101;

INSERT INTO td24_period (listing_id, opened_at, opening_cents)
SELECT listing_id, TIMESTAMPTZ '2026-03-05 09:00+08', 3200 FROM td24_listing
WHERE shop_code = 'N' AND sku_id = 101;

INSERT INTO td24_period (listing_id, opened_at, opening_cents)
SELECT listing_id, TIMESTAMPTZ '2026-03-06 09:00+08', 3300 FROM td24_listing
WHERE shop_code = 'N' AND sku_id = 101
ON CONFLICT (listing_id) WHERE closed_at IS NULL DO NOTHING RETURNING period_id;

SELECT l.listing_id, l.store_code, p.period_id, p.opened_at::date AS opened,
       p.closed_at::date AS closed, p.opening_cents
FROM td24_listing l JOIN td24_period p USING (listing_id)
WHERE l.shop_code = 'N' AND l.sku_id = 101 ORDER BY p.opened_at, p.period_id;

-- 练习一　两个来源账号都把商品叫作 007
CREATE TEMP TABLE td24_source_item (
    source_account text, external_code text,
    listing_id integer NOT NULL REFERENCES td24_listing (listing_id),
    PRIMARY KEY (source_account, external_code)
) ON COMMIT DROP;

INSERT INTO td24_source_item (source_account, external_code, listing_id)
SELECT m.source_account, m.external_code, l.listing_id
FROM (VALUES
    ('north-pos', '007', 'N', 102),
    ('south-pos', '007', 'S', 101),
    ('legacy-n',  'F-9', 'N', 102)
) AS m(source_account, external_code, shop_code, sku_id)
JOIN td24_listing l USING (shop_code, sku_id);

SELECT m.source_account, m.external_code, l.shop_code, l.sku_id, l.store_code
FROM td24_source_item m JOIN td24_listing l USING (listing_id)
WHERE m.external_code = '007' ORDER BY m.source_account;

-- 练习二　重试开卖时，返回原回执还是拒绝改价
ALTER TABLE td24_period
    ADD COLUMN origin text NOT NULL DEFAULT 'desk',
    ADD COLUMN source_account text,
    ADD COLUMN request_key text,
    ADD CONSTRAINT td24_origin_key CHECK (
        (origin = 'desk' AND source_account IS NULL AND request_key IS NULL) OR
        (origin = 'api' AND source_account IS NOT NULL AND request_key IS NOT NULL)
    ),
    ADD CONSTRAINT td24_request_key UNIQUE (source_account, request_key);

INSERT INTO td24_period
    (listing_id, opened_at, opening_cents, origin, source_account, request_key)
SELECT listing_id, TIMESTAMPTZ '2026-03-10 10:00+08', 4000, 'api', 'north-pos', 'R9'
FROM td24_listing WHERE shop_code = 'N' AND sku_id = 102
ON CONFLICT DO NOTHING
RETURNING period_id, listing_id, opening_cents;

INSERT INTO td24_period
    (listing_id, opened_at, opening_cents, origin, source_account, request_key)
SELECT l.listing_id, TIMESTAMPTZ '2026-03-10 10:02+08', a.cents, 'api', 'north-pos', a.req
FROM td24_listing l CROSS JOIN (VALUES ('R9', 4000), ('R9', 3900), ('R10', 4000)) AS a(req, cents)
WHERE l.shop_code = 'N' AND l.sku_id = 102
ON CONFLICT DO NOTHING
RETURNING period_id;

SELECT a.req, a.cents AS sent, old.opening_cents AS saved,
       CASE WHEN (l.listing_id, a.cents) = (old.listing_id, old.opening_cents)
                 THEN '沿用开卖记录 ' || old.period_id
            WHEN old.period_id IS NOT NULL THEN '拒绝同键改内容'
            WHEN live.period_id IS NOT NULL THEN '档案已在售'
            ELSE '状态已变，重新核对' END AS decision
FROM td24_listing l
CROSS JOIN (VALUES (1, 'R9', 4000), (2, 'R9', 3900), (3, 'R10', 4000)) AS a(attempt, req, cents)
LEFT JOIN td24_period old ON old.source_account = 'north-pos' AND old.request_key = a.req
LEFT JOIN td24_period live ON live.listing_id = l.listing_id AND live.closed_at IS NULL
WHERE l.shop_code = 'N' AND l.sku_id = 102 ORDER BY a.attempt;

ROLLBACK;
