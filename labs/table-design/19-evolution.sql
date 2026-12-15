-- 第 19 章　验收一套退货表，再给两个仓库上线质检
-- 在课程库的同一连接中按顺序执行。

-- 用六张表交代每笔数据的来处
BEGIN ISOLATION LEVEL READ COMMITTED;
SET LOCAL search_path TO pg_temp, pg_catalog;
SET LOCAL TIME ZONE 'Asia/Shanghai';

CREATE TEMP TABLE d28_sales (
    order_id bigint PRIMARY KEY
) ON COMMIT DROP;

CREATE TEMP TABLE d28_sold_lines (
    order_id bigint NOT NULL REFERENCES d28_sales,
    sku_id bigint NOT NULL,
    sold_units integer NOT NULL CHECK (sold_units > 0),
    sold_unit_cents bigint NOT NULL CHECK (sold_unit_cents >= 0),
    PRIMARY KEY (order_id, sku_id)
) ON COMMIT DROP;

CREATE TEMP TABLE d28_returns (
    return_id bigint PRIMARY KEY,
    order_id bigint NOT NULL REFERENCES d28_sales,
    request_key text NOT NULL CHECK (request_key <> ''),
    UNIQUE (order_id, request_key),
    UNIQUE (return_id, order_id)
) ON COMMIT DROP;

CREATE TEMP TABLE d28_return_lines (
    return_id bigint NOT NULL,
    order_id bigint NOT NULL,
    sku_id bigint NOT NULL,
    requested_units integer NOT NULL CHECK (requested_units > 0),
    PRIMARY KEY (return_id, sku_id),
    FOREIGN KEY (return_id, order_id) REFERENCES d28_returns (return_id, order_id),
    FOREIGN KEY (order_id, sku_id) REFERENCES d28_sold_lines (order_id, sku_id)
) ON COMMIT DROP;

CREATE TEMP TABLE d28_warehouses (
    warehouse_code text PRIMARY KEY CHECK (warehouse_code <> '')
) ON COMMIT DROP;

CREATE TEMP TABLE d28_receipts (
    warehouse_code text NOT NULL REFERENCES d28_warehouses,
    scan_no bigint NOT NULL,
    return_id bigint NOT NULL,
    sku_id bigint NOT NULL,
    received_units integer NOT NULL CHECK (received_units > 0),
    received_at timestamptz NOT NULL,
    inspected_at timestamptz CHECK (inspected_at >= received_at),
    PRIMARY KEY (warehouse_code, scan_no),
    FOREIGN KEY (return_id, sku_id) REFERENCES d28_return_lines (return_id, sku_id)
) ON COMMIT DROP;

-- 先登记两仓同号，再查一份尚未到货的申请
INSERT INTO d28_sales VALUES (7001), (7002), (7003);
INSERT INTO d28_sold_lines VALUES
    (7001, 101, 2, 3000), (7001, 102, 1, 4000),
    (7002, 101, 1, 3500), (7003, 103, 1, 2500);
INSERT INTO d28_returns VALUES
    (81, 7001, 'a'), (82, 7002, 'a'), (83, 7003, 'c');
INSERT INTO d28_return_lines VALUES
    (81, 7001, 101, 2), (81, 7001, 102, 1),
    (82, 7002, 101, 1), (83, 7003, 103, 1);
INSERT INTO d28_warehouses VALUES ('E'), ('W');
INSERT INTO d28_receipts VALUES
    ('E', 501, 81, 101, 1, '2026-03-05 09:00+08', '2026-03-05 09:20+08'),
    ('E', 502, 81, 101, 1, '2026-03-05 09:00+08', NULL),
    ('E', 503, 81, 102, 1, '2026-03-05 09:00+08', NULL),
    ('W', 501, 82, 101, 1, '2026-03-05 09:05+08', '2026-03-05 09:15+08');

WITH arrivals AS (
    SELECT return_id, sku_id, sum(received_units) AS units
    FROM d28_receipts GROUP BY return_id, sku_id
)
SELECT l.return_id, l.sku_id, l.requested_units,
       coalesce(a.units, 0) AS arrived_units,
       coalesce(a.units, 0)::numeric * s.sold_unit_cents AS arrived_cents
FROM d28_return_lines AS l
JOIN d28_sold_lines AS s USING (order_id, sku_id)
LEFT JOIN arrivals AS a USING (return_id, sku_id)
ORDER BY l.return_id, l.sku_id;

INSERT INTO d28_receipts
    (warehouse_code, scan_no, return_id, sku_id, received_units, received_at)
VALUES ('E', 501, 81, 101, 1, '2026-03-05 09:00+08')
ON CONFLICT (warehouse_code, scan_no) DO NOTHING
RETURNING warehouse_code, scan_no;

SELECT warehouse_code, scan_no, return_id, sku_id, received_units
FROM d28_receipts WHERE scan_no = 501 ORDER BY warehouse_code;

-- 从仓管要的前三条记录推导索引
SELECT scan_no, received_at
FROM d28_receipts
WHERE warehouse_code = 'E' AND inspected_at IS NULL
ORDER BY received_at, scan_no
LIMIT 3;

SAVEPOINT queue_sample;
INSERT INTO d28_sales
SELECT 90000 + n FROM generate_series(1, 20000) AS s(n);
INSERT INTO d28_sold_lines
SELECT 90000 + n, 101, 1, 3000 FROM generate_series(1, 20000) AS s(n);
INSERT INTO d28_returns
SELECT 10000 + n, 90000 + n, 'load' FROM generate_series(1, 20000) AS s(n);
INSERT INTO d28_return_lines
SELECT 10000 + n, 90000 + n, 101, 1 FROM generate_series(1, 20000) AS s(n);
WITH scans AS (
    SELECT n, timestamptz '2026-03-01 08:00+08' + n * interval '1 second' AS arrived
    FROM generate_series(1, 20000) AS s(n)
)
INSERT INTO d28_receipts
SELECT CASE WHEN n % 2 = 0 THEN 'E' ELSE 'W' END, 10000 + n, 10000 + n, 101, 1,
       arrived, CASE WHEN n % 25 <> 0 THEN arrived + interval '1 minute' END
FROM scans;
ANALYZE d28_receipts;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT scan_no, received_at
FROM d28_receipts
WHERE warehouse_code = 'E' AND inspected_at IS NULL
ORDER BY received_at, scan_no
LIMIT 3;

SELECT scan_no, received_at
FROM d28_receipts
WHERE warehouse_code = 'E' AND inspected_at IS NULL
ORDER BY received_at, scan_no
LIMIT 3;

CREATE INDEX d28_receipts_waiting
ON d28_receipts (warehouse_code, received_at, scan_no)
WHERE inspected_at IS NULL;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT scan_no, received_at
FROM d28_receipts
WHERE warehouse_code = 'E' AND inspected_at IS NULL
ORDER BY received_at, scan_no
LIMIT 3;

SELECT scan_no, received_at
FROM d28_receipts
WHERE warehouse_code = 'E' AND inspected_at IS NULL
ORDER BY received_at, scan_no
LIMIT 3;

ROLLBACK TO SAVEPOINT queue_sample;
ANALYZE d28_receipts;

CREATE INDEX d28_receipts_waiting
ON d28_receipts (warehouse_code, received_at, scan_no)
WHERE inspected_at IS NULL;

-- 给已经运行的系统增加质检结果
-- 一袋完好，一袋破损，能共用一条记录吗
ALTER TABLE d28_receipts ADD COLUMN inspection_result text;
ALTER TABLE d28_receipts ADD CONSTRAINT d28_result_value
    CHECK (inspection_result IN ('pass', 'damaged')) NOT VALID;

UPDATE d28_receipts
SET inspected_at = timestamptz '2026-03-05 10:00+08', inspection_result = 'pass'
WHERE warehouse_code = 'E' AND scan_no = 502 AND inspected_at IS NULL
RETURNING warehouse_code, scan_no, inspection_result;

-- 怎样找出两种不完整的记录
ALTER TABLE d28_receipts ADD CONSTRAINT d28_result_pair
    CHECK ((inspected_at IS NULL) = (inspection_result IS NULL)) NOT VALID;

SELECT warehouse_code, scan_no,
       CASE WHEN inspected_at IS NULL THEN '缺质检时间' ELSE '缺质检结论' END AS missing
FROM d28_receipts
WHERE (inspected_at IS NULL) <> (inspection_result IS NULL)
ORDER BY warehouse_code, scan_no;

-- 凭哪两张单据回填
WITH signed_reports(warehouse_code, scan_no, verdict) AS (
    VALUES ('E', 501, 'pass'), ('W', 501, 'damaged')
)
UPDATE d28_receipts AS r SET inspection_result = s.verdict
FROM signed_reports AS s
WHERE (r.warehouse_code, r.scan_no) = (s.warehouse_code, s.scan_no)
  AND r.inspected_at IS NOT NULL AND r.inspection_result IS NULL;

ALTER TABLE d28_receipts VALIDATE CONSTRAINT d28_result_value;
ALTER TABLE d28_receipts VALIDATE CONSTRAINT d28_result_pair;

SELECT warehouse_code, scan_no, inspected_at IS NOT NULL AS inspected, inspection_result
FROM d28_receipts ORDER BY warehouse_code, scan_no;

-- 练习一　两份退货申请能不能一起超出原销量
INSERT INTO d28_returns VALUES (84, 7001, 'later');
SAVEPOINT extra_line;
INSERT INTO d28_return_lines VALUES (84, 7001, 101, 1);

SELECT s.order_id, s.sku_id, s.sold_units, sum(l.requested_units) AS requested
FROM d28_sold_lines AS s JOIN d28_return_lines AS l USING (order_id, sku_id)
GROUP BY s.order_id, s.sku_id, s.sold_units
HAVING sum(l.requested_units) > s.sold_units
ORDER BY s.order_id, s.sku_id;

ROLLBACK TO SAVEPOINT extra_line;

SELECT sold_units FROM d28_sold_lines
WHERE order_id = 7001 AND sku_id = 101
FOR UPDATE;

INSERT INTO d28_return_lines (return_id, order_id, sku_id, requested_units)
SELECT 84, s.order_id, s.sku_id, 1
FROM d28_sold_lines AS s
WHERE s.order_id = 7001 AND s.sku_id = 101
  AND s.sold_units >= 1 + (
      SELECT coalesce(sum(l.requested_units), 0) FROM d28_return_lines AS l
      WHERE l.order_id = s.order_id AND l.sku_id = s.sku_id
  )
RETURNING return_id, sku_id, requested_units;

-- 练习二　仓内扫描号与箱号是两种身份
CREATE TEMP TABLE d28_boxes (
    warehouse_code text NOT NULL REFERENCES d28_warehouses,
    box_no text NOT NULL,
    PRIMARY KEY (warehouse_code, box_no)
) ON COMMIT DROP;
CREATE TEMP TABLE d28_box_scans (
    warehouse_code text NOT NULL,
    scan_no bigint NOT NULL,
    box_no text NOT NULL,
    PRIMARY KEY (warehouse_code, scan_no),
    FOREIGN KEY (warehouse_code, scan_no) REFERENCES d28_receipts,
    FOREIGN KEY (warehouse_code, box_no) REFERENCES d28_boxes
) ON COMMIT DROP;
INSERT INTO d28_boxes VALUES ('E', 'BX-1'), ('W', 'BX-1');
INSERT INTO d28_box_scans VALUES ('E', 501, 'BX-1'), ('E', 503, 'BX-1'), ('W', 501, 'BX-1');

SELECT b.warehouse_code, b.box_no, count(r.scan_no) AS scans,
       count(DISTINCT r.sku_id) AS different_skus
FROM d28_boxes AS b
LEFT JOIN d28_box_scans AS m USING (warehouse_code, box_no)
LEFT JOIN d28_receipts AS r ON (r.warehouse_code, r.scan_no) = (m.warehouse_code, m.scan_no)
GROUP BY b.warehouse_code, b.box_no
ORDER BY b.warehouse_code, b.box_no;

ROLLBACK;
