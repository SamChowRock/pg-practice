-- 第 18 章　从第一范式到第四范式，拆表并保留成交快照
-- 在课程库的同一连接中按顺序执行。

-- 把重复的商品栏展开，每行放一项商品
BEGIN;
SET LOCAL search_path = pg_temp, pg_catalog;

CREATE TEMP TABLE receipt_wide (
    order_id           integer NOT NULL,
    ordered_on         date NOT NULL,
    sku                text NOT NULL,
    sku_name           text NOT NULL,
    brand_code         text NOT NULL,
    brand_name         text NOT NULL,
    catalog_unit_cents integer NOT NULL CHECK (catalog_unit_cents >= 0),
    quantity           integer NOT NULL CHECK (quantity > 0),
    sold_unit_cents    integer NOT NULL CHECK (sold_unit_cents >= 0),
    PRIMARY KEY (order_id, sku)
);

INSERT INTO receipt_wide VALUES
    (701, DATE '2026-03-01', 'BEAN',   '浅焙豆', 'B1', '山岚', 3600, 2, 3000),
    (701, DATE '2026-03-01', 'FILTER', '滤纸',   'B1', '山岚', 1200, 1, 1000),
    (702, DATE '2026-03-02', 'BEAN',   '浅焙豆', 'B1', '山岚', 3600, 1, 3400),
    (702, DATE '2026-03-02', 'CUP',    '搪瓷杯', 'B2', '石桥', 2500, 1, 2400);

SELECT order_id, sku, quantity, sold_unit_cents
FROM receipt_wide
ORDER BY order_id, sku;

-- 试着改一格，再删掉最后一笔销量
SAVEPOINT try_wide_edits;

UPDATE receipt_wide
SET brand_name = '山岚工坊'
WHERE order_id = 701 AND sku = 'BEAN';

SELECT brand_code, count(*) AS copies,
       count(DISTINCT brand_name) AS different_names
FROM receipt_wide
GROUP BY brand_code
HAVING count(DISTINCT brand_name) > 1;

DELETE FROM receipt_wide WHERE order_id = 702;

SELECT count(*) AS cup_catalog_rows
FROM receipt_wide WHERE sku = 'CUP';

ROLLBACK TO SAVEPOINT try_wide_edits;
RELEASE SAVEPOINT try_wide_edits;

-- 把只依赖单号或货号的事实搬走（2NF）
CREATE TEMP TABLE sale_order (
    order_id integer PRIMARY KEY,
    ordered_on date NOT NULL
);
CREATE TEMP TABLE catalog_sku (
    sku text PRIMARY KEY,
    sku_name text NOT NULL,
    brand_code text NOT NULL,
    brand_name text NOT NULL,
    catalog_unit_cents integer NOT NULL CHECK (catalog_unit_cents >= 0)
);
CREATE TEMP TABLE sale_line (
    order_id integer REFERENCES sale_order (order_id),
    sku text REFERENCES catalog_sku (sku),
    quantity integer NOT NULL CHECK (quantity > 0),
    sold_unit_cents integer NOT NULL CHECK (sold_unit_cents >= 0),
    PRIMARY KEY (order_id, sku)
);

INSERT INTO sale_order
SELECT DISTINCT order_id, ordered_on FROM receipt_wide;

INSERT INTO catalog_sku
SELECT DISTINCT sku, sku_name, brand_code, brand_name, catalog_unit_cents
FROM receipt_wide;

INSERT INTO sale_line
SELECT order_id, sku, quantity, sold_unit_cents FROM receipt_wide;

SELECT brand_code, brand_name, count(*) AS sku_count
FROM catalog_sku
GROUP BY brand_code, brand_name
ORDER BY brand_code;

-- 让品牌号直接负责品牌名（3NF）
CREATE TEMP TABLE brand (
    brand_code text PRIMARY KEY,
    brand_name text NOT NULL
);
INSERT INTO brand
SELECT DISTINCT brand_code, brand_name FROM catalog_sku;

ALTER TABLE catalog_sku
    ADD FOREIGN KEY (brand_code) REFERENCES brand (brand_code);
ALTER TABLE catalog_sku DROP COLUMN brand_name;

-- 一名专员能在两家店轮值，排班表符合 BCNF 吗
-- 每张表都守住了自己的键
WITH staff(person, job) AS (
    VALUES ('小杨', '质检'), ('小陈', '点收'), ('小周', '质检')
), roster(shop, person) AS (
    VALUES ('东店', '小杨'), ('西店', '小杨'), ('东店', '小陈'), ('东店', '小周')
)
SELECT r.shop, s.job, count(*) AS people
FROM roster AS r JOIN staff AS s USING (person)
GROUP BY r.shop, s.job
HAVING count(*) > 1;

-- 把四张表连回去，检验少了什么、多了什么
CREATE TEMP VIEW receipt_rebuilt AS
SELECT l.order_id, o.ordered_on, l.sku, s.sku_name,
       s.brand_code, b.brand_name, s.catalog_unit_cents,
       l.quantity, l.sold_unit_cents
FROM sale_line AS l
JOIN sale_order AS o ON o.order_id = l.order_id
JOIN catalog_sku AS s ON s.sku = l.sku
JOIN brand AS b ON b.brand_code = s.brand_code;

CREATE TEMP VIEW receipt_difference AS
WITH missing AS (
    SELECT * FROM receipt_wide EXCEPT ALL SELECT * FROM receipt_rebuilt
), extra AS (
    SELECT * FROM receipt_rebuilt EXCEPT ALL SELECT * FROM receipt_wide
)
SELECT (SELECT count(*) FROM missing) AS missing_rows,
       (SELECT count(*) FROM extra) AS extra_rows;

SELECT missing_rows, extra_rows FROM receipt_difference;

WITH goods AS (
    SELECT order_id, sku FROM sale_line WHERE order_id = 701
), terms AS (
    SELECT order_id, quantity, sold_unit_cents FROM sale_line WHERE order_id = 701
)
SELECT g.sku, t.quantity, t.sold_unit_cents
FROM goods AS g JOIN terms AS t ON t.order_id = g.order_id
EXCEPT ALL
SELECT sku, quantity, sold_unit_cents FROM sale_line WHERE order_id = 701
ORDER BY sku;

-- 第四范式（4NF）与多值依赖，门店的两份名单能否分开存
-- 先问店长，杯子能不能在 App 里退
CREATE TEMP TABLE return_rule (
    shop_code text,
    sku text REFERENCES catalog_sku (sku),
    channel text,
    PRIMARY KEY (shop_code, sku, channel)
);
INSERT INTO return_rule (shop_code, sku, channel) VALUES
    ('N', 'BEAN', 'APP'), ('N', 'BEAN', 'DESK'),
    ('N', 'CUP',  'APP'), ('N', 'CUP',  'DESK');

-- 各存一份名单，用 JOIN 验收
CREATE TEMP TABLE return_sku (
    shop_code text,
    sku text REFERENCES catalog_sku (sku),
    PRIMARY KEY (shop_code, sku)
);
CREATE TEMP TABLE return_channel (
    shop_code text,
    channel text,
    PRIMARY KEY (shop_code, channel)
);
INSERT INTO return_sku SELECT DISTINCT shop_code, sku FROM return_rule;
INSERT INTO return_channel SELECT DISTINCT shop_code, channel FROM return_rule;

CREATE TEMP VIEW return_combinations AS
SELECT s.shop_code, s.sku, c.channel
FROM return_sku AS s JOIN return_channel AS c USING (shop_code);

WITH missing AS (
    SELECT * FROM return_rule EXCEPT ALL SELECT * FROM return_combinations
), extra AS (
    SELECT * FROM return_combinations EXCEPT ALL SELECT * FROM return_rule
)
SELECT (SELECT count(*) FROM return_combinations) AS rebuilt_rows,
       (SELECT count(*) FROM missing) AS missing_rows,
       (SELECT count(*) FROM extra) AS extra_rows;

SAVEPOINT add_return_sku;
INSERT INTO return_sku VALUES ('N', 'FILTER'), ('S', 'CUP');

SELECT shop_code, sku, channel FROM return_combinations
WHERE shop_code = 'N' AND sku = 'FILTER' ORDER BY channel;

SELECT (SELECT count(*) FROM return_sku WHERE shop_code = 'S') AS listed_skus,
       (SELECT count(*) FROM return_channel WHERE shop_code = 'S') AS open_channels,
       (SELECT count(*) FROM return_combinations WHERE shop_code = 'S') AS allowed_pairs;

ROLLBACK TO SAVEPOINT add_return_sku;
RELEASE SAVEPOINT add_return_sku;

-- 改一条业务规则，找出错误拆表放行了什么
SAVEPOINT cup_at_counter;
DELETE FROM return_rule
WHERE shop_code = 'N' AND sku = 'CUP' AND channel = 'APP';

CREATE TEMP VIEW rules_from_two_lists AS
SELECT s.shop_code, s.sku, c.channel
FROM (SELECT DISTINCT shop_code, sku FROM return_rule) AS s
JOIN (SELECT DISTINCT shop_code, channel FROM return_rule) AS c USING (shop_code);

SELECT shop_code, sku, channel FROM rules_from_two_lists
EXCEPT
SELECT shop_code, sku, channel FROM return_rule
ORDER BY shop_code, sku, channel;

ROLLBACK TO SAVEPOINT cup_at_counter;
RELEASE SAVEPOINT cup_at_counter;

-- 改目录价后，旧收据该从哪一列算
ALTER TABLE sale_line
    ADD COLUMN line_cents bigint
    GENERATED ALWAYS AS (quantity::bigint * sold_unit_cents) STORED;

UPDATE catalog_sku SET catalog_unit_cents = 4000 WHERE sku = 'BEAN';

SELECT l.order_id, sum(l.line_cents) AS receipt_cents,
       sum(l.quantity::bigint * s.catalog_unit_cents) AS at_today_cents
FROM sale_line AS l
JOIN catalog_sku AS s ON s.sku = l.sku
GROUP BY l.order_id
ORDER BY l.order_id;

SELECT missing_rows, extra_rows FROM receipt_difference;

-- 订单合计存第二份，谁来发现漏写
INSERT INTO sale_order VALUES (703, DATE '2026-03-03');

CREATE TEMP VIEW expected_order_total AS
SELECT o.order_id, coalesce(sum(l.line_cents), 0) AS item_cents
FROM sale_order AS o
LEFT JOIN sale_line AS l ON l.order_id = o.order_id
GROUP BY o.order_id;

CREATE TEMP TABLE order_total_cache (
    order_id integer PRIMARY KEY REFERENCES sale_order (order_id),
    item_cents bigint NOT NULL CHECK (item_cents >= 0)
);
INSERT INTO order_total_cache
SELECT order_id, item_cents FROM expected_order_total;

INSERT INTO sale_line (order_id, sku, quantity, sold_unit_cents)
VALUES (703, 'FILTER', 2, 1100);

SELECT e.order_id, c.item_cents AS cached_cents, e.item_cents AS rebuilt_cents
FROM expected_order_total AS e
LEFT JOIN order_total_cache AS c ON c.order_id = e.order_id
WHERE c.item_cents IS DISTINCT FROM e.item_cents
ORDER BY e.order_id;

SELECT order_id FROM sale_order WHERE order_id = 703 FOR UPDATE;

INSERT INTO order_total_cache AS c (order_id, item_cents)
SELECT order_id, item_cents FROM expected_order_total WHERE order_id = 703
ON CONFLICT (order_id) DO UPDATE SET item_cents = EXCLUDED.item_cents
WHERE c.item_cents IS DISTINCT FROM EXCLUDED.item_cents
RETURNING c.order_id, c.item_cents;

-- 练习一　同一货号有两家供应商，每家还有起订量
CREATE TEMP TABLE supplier (
    supplier_id text PRIMARY KEY,
    supplier_name text NOT NULL
);
CREATE TEMP TABLE supplier_quote (
    supplier_id text REFERENCES supplier (supplier_id),
    sku text REFERENCES catalog_sku (sku),
    min_quantity integer CHECK (min_quantity > 0),
    unit_cents integer NOT NULL CHECK (unit_cents >= 0),
    PRIMARY KEY (supplier_id, sku, min_quantity)
);
INSERT INTO supplier VALUES ('A', '甲供货商'), ('B', '乙供货商');
INSERT INTO supplier_quote VALUES
    ('A', 'BEAN',   1, 2700),
    ('A', 'BEAN',  10, 2400),
    ('B', 'BEAN',   1, 2600),
    ('A', 'FILTER', 1,  700);

SELECT s.supplier_name, q.sku, q.min_quantity, q.unit_cents
FROM supplier_quote AS q
JOIN supplier AS s ON s.supplier_id = q.supplier_id
WHERE q.supplier_id = 'A' AND q.sku = 'BEAN' AND q.min_quantity <= 12
ORDER BY q.min_quantity DESC
LIMIT 1;

-- 练习二　会员说积分少扣了一次，能从流水查回来吗
CREATE TEMP TABLE points_account (
    member_id integer PRIMARY KEY,
    opening_points bigint NOT NULL,
    cached_points bigint NOT NULL
);
CREATE TEMP TABLE points_event (
    member_id integer REFERENCES points_account (member_id),
    source_event text NOT NULL,
    delta_points integer NOT NULL CHECK (delta_points <> 0),
    PRIMARY KEY (member_id, source_event)
);
INSERT INTO points_account VALUES (17, 100, 130), (18, 40, 40);
INSERT INTO points_event VALUES (17, 'earn-4', 30), (17, 'redeem-7', -20);

WITH accepted AS (
    INSERT INTO points_event VALUES (17, 'redeem-7', -20)
    ON CONFLICT (member_id, source_event) DO NOTHING
    RETURNING member_id, delta_points
)
UPDATE points_account AS a
SET cached_points = a.cached_points + n.delta_points
FROM accepted AS n
WHERE a.member_id = n.member_id
RETURNING a.member_id, a.cached_points;

SELECT a.member_id, a.cached_points,
       a.opening_points + coalesce(sum(e.delta_points), 0) AS rebuilt_points
FROM points_account AS a
LEFT JOIN points_event AS e ON e.member_id = a.member_id
GROUP BY a.member_id, a.cached_points, a.opening_points
ORDER BY a.member_id;

ROLLBACK;
