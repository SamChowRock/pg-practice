-- 第 16 章　退货怎样分箱，外键怎样防止串单
-- 在课程库的同一连接中按顺序执行。

-- 一张单可以没有预约，一次预约属于几张单
BEGIN;
SET LOCAL search_path TO pg_temp, pg_catalog;

CREATE TEMP TABLE td25_shop (shop_code text PRIMARY KEY);
INSERT INTO td25_shop VALUES ('N'), ('S');

CREATE TEMP TABLE td25_request (
    return_id integer PRIMARY KEY,
    shop_code text NOT NULL REFERENCES td25_shop ON DELETE RESTRICT,
    submitted boolean NOT NULL DEFAULT false
);
CREATE TEMP TABLE td25_line (
    line_id integer PRIMARY KEY,
    return_id integer NOT NULL REFERENCES td25_request ON DELETE RESTRICT,
    sku_code text NOT NULL,
    requested_qty integer NOT NULL CHECK (requested_qty > 0),
    UNIQUE (return_id, line_id)
);
CREATE TEMP TABLE td25_pickup (
    booking_id text PRIMARY KEY,
    return_id integer NOT NULL UNIQUE REFERENCES td25_request ON DELETE RESTRICT,
    pickup_day date NOT NULL
);

INSERT INTO td25_request VALUES (70, 'N', true), (80, 'S', true), (90, 'N', false);
INSERT INTO td25_line VALUES (701, 70, 'CUP', 3), (702, 70, 'FILTER', 1), (801, 80, 'TRAY', 1);
INSERT INTO td25_pickup VALUES ('P17', 70, DATE '2026-04-01');

SELECT r.return_id, count(p.booking_id) AS current_pickups
FROM td25_request AS r
LEFT JOIN td25_pickup AS p ON p.return_id = r.return_id
GROUP BY r.return_id ORDER BY r.return_id;

-- 两个编号都查得到，为什么能够串单
CREATE TEMP TABLE td25_desk (desk_code text PRIMARY KEY);
INSERT INTO td25_desk VALUES ('D1'), ('D2');

CREATE TEMP TABLE td25_parcel (
    parcel_id integer PRIMARY KEY,
    return_id integer NOT NULL REFERENCES td25_request ON DELETE RESTRICT,
    desk_code text REFERENCES td25_desk ON DELETE SET NULL,
    UNIQUE (return_id, parcel_id)
);
INSERT INTO td25_parcel VALUES (501, 70, 'D1'), (502, 70, 'D2'), (601, 80, NULL);

SAVEPOINT before_loose_design;
CREATE TEMP TABLE td25_loose_pack (
    parcel_id integer REFERENCES td25_parcel,
    line_id integer REFERENCES td25_line,
    packed_qty integer NOT NULL CHECK (packed_qty > 0),
    PRIMARY KEY (parcel_id, line_id)
);
INSERT INTO td25_loose_pack VALUES (501, 801, 1);

SELECT p.parcel_id, p.return_id AS box_return, br.shop_code AS box_shop,
       l.line_id, l.return_id AS line_return, lr.shop_code AS line_shop
FROM td25_loose_pack AS a
JOIN td25_parcel AS p ON p.parcel_id = a.parcel_id
JOIN td25_line AS l ON l.line_id = a.line_id
JOIN td25_request AS br ON br.return_id = p.return_id
JOIN td25_request AS lr ON lr.return_id = l.return_id
WHERE p.return_id <> l.return_id;

ROLLBACK TO SAVEPOINT before_loose_design;
RELEASE SAVEPOINT before_loose_design;

-- 让箱和商品行认同一个单号
CREATE TEMP TABLE td25_pack (
    return_id integer NOT NULL,
    parcel_id integer NOT NULL,
    line_id integer NOT NULL,
    packed_qty integer NOT NULL CHECK (packed_qty > 0),
    PRIMARY KEY (return_id, parcel_id, line_id),
    CONSTRAINT td25_pack_parcel_fk FOREIGN KEY (return_id, parcel_id)
        REFERENCES td25_parcel (return_id, parcel_id) ON DELETE CASCADE,
    CONSTRAINT td25_pack_line_fk FOREIGN KEY (return_id, line_id)
        REFERENCES td25_line (return_id, line_id) ON DELETE RESTRICT
);
INSERT INTO td25_pack (return_id, parcel_id, line_id, packed_qty) VALUES
    (70, 501, 701, 2), (70, 501, 702, 1), (70, 502, 701, 1), (80, 601, 801, 1);

SELECT parcel_id, line_id, packed_qty FROM td25_pack
WHERE return_id = 70 ORDER BY parcel_id, line_id;

-- 撤掉一个箱、一条商品行或一个分拣台
SAVEPOINT before_dismantling;
DELETE FROM td25_parcel WHERE parcel_id = 501;

SELECT (SELECT count(*) FROM td25_line WHERE return_id = 70) AS return_lines,
       (SELECT sum(requested_qty) FROM td25_line WHERE return_id = 70) AS requested_units,
       (SELECT sum(packed_qty) FROM td25_pack WHERE return_id = 70) AS still_packed;

DELETE FROM td25_desk WHERE desk_code = 'D2';
SELECT parcel_id, return_id, desk_code FROM td25_parcel WHERE parcel_id = 502;

ROLLBACK TO SAVEPOINT before_dismantling;
RELEASE SAVEPOINT before_dismantling;

-- “提交后至少一行”由哪一次写入保证
SAVEPOINT empty_submission;
UPDATE td25_request SET submitted = true WHERE return_id = 90;

SELECT r.return_id AS submitted_without_lines
FROM td25_request AS r
WHERE r.submitted AND NOT EXISTS (
    SELECT 1 FROM td25_line AS l WHERE l.return_id = r.return_id
);

ROLLBACK TO SAVEPOINT empty_submission;
RELEASE SAVEPOINT empty_submission;

UPDATE td25_request AS r SET submitted = true
WHERE r.return_id = 90 AND NOT r.submitted
  AND EXISTS (SELECT 1 FROM td25_line AS l WHERE l.return_id = r.return_id)
RETURNING r.return_id;

SAVEPOINT extra_cup;
UPDATE td25_pack SET packed_qty = 3
WHERE return_id = 70 AND parcel_id = 501 AND line_id = 701;

SELECT l.line_id, l.requested_qty, sum(a.packed_qty) AS packed_units
FROM td25_line AS l JOIN td25_pack AS a USING (return_id, line_id)
GROUP BY l.line_id, l.requested_qty HAVING sum(a.packed_qty) > l.requested_qty;

ROLLBACK TO SAVEPOINT extra_cup;
RELEASE SAVEPOINT extra_cup;

-- 练习一　入库照片可以晚些认领，能否只填半个单号
CREATE TEMP TABLE td25_receipt (
    warehouse_code text,
    receipt_no integer,
    PRIMARY KEY (warehouse_code, receipt_no)
);
CREATE TEMP TABLE td25_photo (
    photo_id integer PRIMARY KEY,
    warehouse_code text,
    receipt_no integer,
    CONSTRAINT td25_photo_receipt_fk FOREIGN KEY (warehouse_code, receipt_no)
        REFERENCES td25_receipt (warehouse_code, receipt_no) MATCH FULL ON DELETE RESTRICT
);
INSERT INTO td25_receipt VALUES ('A', 7), ('B', 7);
INSERT INTO td25_photo VALUES (1, 'A', 7), (2, 'A', 7), (3, 'B', 7), (4, NULL, NULL);

SELECT warehouse_code, receipt_no, count(*) AS photos FROM td25_photo
GROUP BY warehouse_code, receipt_no ORDER BY warehouse_code NULLS LAST, receipt_no;

-- 练习二　撤销拣货波次，任务要回哪家店
CREATE TEMP TABLE td25_wave (
    shop_code text REFERENCES td25_shop,
    wave_no integer,
    PRIMARY KEY (shop_code, wave_no)
);
CREATE TEMP TABLE td25_task (
    shop_code text REFERENCES td25_shop,
    task_no integer,
    wave_no integer,
    PRIMARY KEY (shop_code, task_no),
    FOREIGN KEY (shop_code, wave_no) REFERENCES td25_wave (shop_code, wave_no)
        MATCH SIMPLE ON DELETE SET NULL (wave_no)
);
INSERT INTO td25_wave VALUES ('N', 7), ('S', 7), ('S', 8);
INSERT INTO td25_task VALUES ('N', 101, 7), ('N', 102, 7), ('N', 103, NULL), ('S', 101, 7);

DELETE FROM td25_wave WHERE shop_code = 'N' AND wave_no = 7;
SELECT shop_code, task_no, wave_no FROM td25_task ORDER BY shop_code, task_no;

ROLLBACK;
