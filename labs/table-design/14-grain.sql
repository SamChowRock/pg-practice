-- 第 14 章　一张售后单分两次到仓，一行该记什么
-- 在课程库的同一连接中按顺序执行。

-- 先试客服手里的那张汇总表
BEGIN;
SET LOCAL search_path TO pg_temp, pg_catalog;
SET LOCAL TIME ZONE 'Asia/Shanghai';

CREATE TEMP TABLE td23_flat (
    order_id integer, request_no integer, sku_id integer,
    requested_qty integer, receipt_line_no text, received_qty integer,
    PRIMARY KEY (order_id, request_no, sku_id)
) ON COMMIT DROP;

INSERT INTO td23_flat VALUES
    (1001, 1, 101, 2, 'W31-1', 1),
    (1001, 1, 102, 1, NULL, NULL);

UPDATE td23_flat SET receipt_line_no = 'W36-1', received_qty = 1
WHERE order_id = 1001 AND request_no = 1 AND sku_id = 101;

SELECT sku_id, requested_qty, receipt_line_no, received_qty
FROM td23_flat ORDER BY sku_id;

SELECT sum(requested_qty) AS reported_requested,
       sum(received_qty) AS reported_received
FROM (VALUES
    (101, 2, 'W31-1', 1),
    (101, 2, 'W36-1', 1),
    (102, 1, NULL,    NULL)
) AS copied(sku_id, requested_qty, receipt_line_no, received_qty);

-- 顺着申请表和点收凭据定列的归属
CREATE TEMP TABLE td23_order (
    order_id integer PRIMARY KEY
) ON COMMIT DROP;

CREATE TEMP TABLE td23_order_item (
    order_id integer REFERENCES td23_order (order_id),
    sku_id integer,
    sold_qty integer NOT NULL CHECK (sold_qty > 0),
    PRIMARY KEY (order_id, sku_id)
) ON COMMIT DROP;

INSERT INTO td23_order VALUES (1001);
INSERT INTO td23_order_item VALUES (1001, 101, 2), (1001, 102, 1);

CREATE TEMP TABLE td23_request (
    order_id integer REFERENCES td23_order (order_id),
    request_no integer,
    submitted_on date NOT NULL,
    PRIMARY KEY (order_id, request_no)
) ON COMMIT DROP;

CREATE TEMP TABLE td23_request_line (
    order_id integer, request_no integer, sku_id integer,
    requested_qty integer NOT NULL CHECK (requested_qty > 0),
    reason text NOT NULL,
    PRIMARY KEY (order_id, request_no, sku_id),
    FOREIGN KEY (order_id, request_no) REFERENCES td23_request (order_id, request_no),
    FOREIGN KEY (order_id, sku_id) REFERENCES td23_order_item (order_id, sku_id)
) ON COMMIT DROP;

CREATE TEMP TABLE td23_receipt (
    receipt_line_no text PRIMARY KEY,
    order_id integer NOT NULL, request_no integer NOT NULL, sku_id integer NOT NULL,
    counted_at timestamptz NOT NULL,
    received_qty integer NOT NULL CHECK (received_qty > 0),
    FOREIGN KEY (order_id, request_no, sku_id)
        REFERENCES td23_request_line (order_id, request_no, sku_id)
) ON COMMIT DROP;

INSERT INTO td23_request VALUES (1001, 1, DATE '2026-03-04');
INSERT INTO td23_request_line VALUES
    (1001, 1, 101, 2, '买多了'),
    (1001, 1, 102, 1, '规格选错');

INSERT INTO td23_receipt VALUES
    ('W31-1', 1001, 1, 101, '2026-03-06 09:05+08', 1),
    ('W36-1', 1001, 1, 101, '2026-03-08 16:10+08', 1);

-- 让客服的两个问题各自得到答案
SELECT sku_id, l.requested_qty AS requested,
       coalesce(sum(r.received_qty), 0) AS received,
       l.requested_qty - coalesce(sum(r.received_qty), 0) AS remaining
FROM td23_request_line l
LEFT JOIN td23_receipt r USING (order_id, request_no, sku_id)
WHERE order_id = 1001 AND request_no = 1
GROUP BY sku_id, l.requested_qty ORDER BY sku_id;

SELECT receipt_line_no, counted_at, received_qty,
       sum(received_qty) OVER (ORDER BY counted_at, receipt_line_no) AS received_so_far
FROM td23_receipt
WHERE order_id = 1001 AND request_no = 1 AND sku_id = 101
ORDER BY counted_at, receipt_line_no;

-- 练习一　一只包裹里装了两种规格
CREATE TEMP TABLE td23_parcel (
    parcel_no text PRIMARY KEY,
    signed_at timestamptz NOT NULL
) ON COMMIT DROP;

INSERT INTO td23_parcel VALUES
    ('P31', '2026-03-06 08:57+08'), ('P36', '2026-03-08 16:00+08');

ALTER TABLE td23_receipt ADD COLUMN parcel_no text REFERENCES td23_parcel (parcel_no);
UPDATE td23_receipt AS r SET parcel_no = m.parcel_no
FROM (VALUES ('W31-1', 'P31'), ('W36-1', 'P36')) AS m(receipt_line_no, parcel_no)
WHERE r.receipt_line_no = m.receipt_line_no;
ALTER TABLE td23_receipt ALTER COLUMN parcel_no SET NOT NULL;

INSERT INTO td23_receipt
    (receipt_line_no, order_id, request_no, sku_id, counted_at, received_qty, parcel_no)
VALUES ('W36-2', 1001, 1, 102, '2026-03-08 16:20+08', 1, 'P36');

SELECT p.parcel_no, p.signed_at, count(r.receipt_line_no) AS receipt_lines,
       coalesce(sum(r.received_qty), 0) AS pieces
FROM td23_parcel p LEFT JOIN td23_receipt r USING (parcel_no)
GROUP BY p.parcel_no, p.signed_at ORDER BY p.parcel_no;

-- 练习二　第二份申请还能再退一袋豆吗
SAVEPOINT second_request;
INSERT INTO td23_request VALUES (1001, 2, DATE '2026-03-09');
INSERT INTO td23_request_line VALUES (1001, 2, 101, 1, '再退一袋');

SELECT order_id, sku_id, o.sold_qty, sum(l.requested_qty) AS requested_total
FROM td23_order_item o JOIN td23_request_line l USING (order_id, sku_id)
GROUP BY order_id, sku_id, o.sold_qty
HAVING sum(l.requested_qty) > o.sold_qty;

ROLLBACK TO SAVEPOINT second_request;
RELEASE SAVEPOINT second_request;

SELECT order_id, sku_id FROM td23_order_item
WHERE order_id = 1001 AND sku_id = 101 FOR UPDATE;

SELECT o.sold_qty - coalesce(sum(l.requested_qty), 0) AS still_claimable
FROM td23_order_item o LEFT JOIN td23_request_line l USING (order_id, sku_id)
WHERE order_id = 1001 AND sku_id = 101
GROUP BY o.sold_qty;

ROLLBACK;
