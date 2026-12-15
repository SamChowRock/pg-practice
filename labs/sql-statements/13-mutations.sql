-- 第 13 章　UPDATE 与 DELETE 修改货位和配货单
-- 在课程库的同一连接中按顺序执行。

-- 用 WHERE 把数量条件放进写入
BEGIN;
CREATE TEMP TABLE pick_bin (
    bin_id integer PRIMARY KEY,
    remaining integer NOT NULL CHECK (remaining >= 0)
);
INSERT INTO pick_bin VALUES (1, 5), (2, 1);
COMMIT;

SELECT bin_id, remaining, remaining >= 2 AS can_pick,
       remaining - 2 AS after_if_picked
FROM pick_bin
ORDER BY bin_id;

BEGIN;
UPDATE pick_bin
SET remaining = remaining - 2
WHERE remaining >= 2
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

UPDATE pick_bin
SET remaining = remaining - 2
WHERE bin_id = 2 AND remaining >= 2
RETURNING bin_id, remaining;

UPDATE pick_bin SET remaining = remaining
WHERE bin_id = 2
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

ROLLBACK;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

-- 一张盘点单，怎样保留写对的第一步
BEGIN;
UPDATE pick_bin SET remaining = 7
WHERE bin_id = 1 AND remaining = 5
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

SAVEPOINT first_bin_done;

UPDATE pg_temp.pick_bin SET remaining = 0
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

ROLLBACK TO SAVEPOINT first_bin_done;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

UPDATE pick_bin SET remaining = 0
WHERE bin_id = 2 AND remaining = 1
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

RELEASE SAVEPOINT first_bin_done;
COMMIT;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

-- UPDATE … FROM 补货，先数每个货位能匹配几张单
BEGIN;
CREATE TEMP TABLE lesson09_restock_line (
    line_no integer PRIMARY KEY,
    bin_id integer NOT NULL REFERENCES pick_bin (bin_id),
    units integer NOT NULL CHECK (units > 0)
) ON COMMIT DROP;

INSERT INTO lesson09_restock_line (line_no, bin_id, units)
VALUES (11, 1, 2), (12, 1, 3), (13, 2, 4);

SELECT b.bin_id, r.line_no, b.remaining, r.units,
       b.remaining + r.units AS one_match_would_give
FROM pick_bin AS b
JOIN lesson09_restock_line AS r ON r.bin_id = b.bin_id
ORDER BY b.bin_id, r.line_no;

WITH delivered AS (
    SELECT bin_id, sum(units) AS total_units
    FROM lesson09_restock_line
    GROUP BY bin_id
)
UPDATE pick_bin AS b
SET remaining = b.remaining + d.total_units
FROM delivered AS d
WHERE b.bin_id = d.bin_id
RETURNING b.bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

COMMIT;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

-- DELETE 删除哪一张草稿
BEGIN;
CREATE TEMP TABLE lesson09_slip (
    slip_no integer PRIMARY KEY,
    bin_id integer NOT NULL REFERENCES pick_bin (bin_id),
    requested integer NOT NULL CHECK (requested > 0),
    state text NOT NULL CHECK (state IN ('draft', 'issued'))
) ON COMMIT DROP;

INSERT INTO lesson09_slip (slip_no, bin_id, requested, state)
VALUES (501, 1, 2, 'draft'), (502, 1, 1, 'issued'), (503, 2, 3, 'draft');

SELECT slip_no, state FROM lesson09_slip WHERE bin_id = 1 ORDER BY slip_no;

DELETE FROM lesson09_slip
WHERE slip_no = 501 AND state = 'draft'
RETURNING slip_no, bin_id, requested, state;

DELETE FROM lesson09_slip
WHERE slip_no = 501 AND state = 'draft'
RETURNING slip_no;

SELECT slip_no, state FROM lesson09_slip ORDER BY slip_no;
COMMIT;

-- 练习一　两步调拨，不能只增加目的货位
-- 先试一笔库存不足的调拨
BEGIN;
UPDATE pick_bin SET remaining = remaining - 13
WHERE bin_id = 1 AND remaining >= 13
RETURNING bin_id, remaining;

ROLLBACK;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

-- 扣到了货，扫描的目的地却不存在
BEGIN;
UPDATE pick_bin SET remaining = remaining - 4
WHERE bin_id = 1 AND remaining >= 4
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

UPDATE pick_bin SET remaining = remaining + 4
WHERE bin_id = 3
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

ROLLBACK;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

-- 重扫后再做一笔
BEGIN;
UPDATE pick_bin SET remaining = remaining - 4
WHERE bin_id = 1 AND remaining >= 4
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

UPDATE pick_bin SET remaining = remaining + 4
WHERE bin_id = 2
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

SELECT count(*) AS bins, sum(remaining) AS total_remaining FROM pick_bin;

DO $check$
BEGIN
    IF (SELECT count(*) FROM pick_bin WHERE bin_id IN (1, 2) AND remaining = 8) <> 2 THEN
        RAISE EXCEPTION '请检查两个货位的调拨回执';
    END IF;
END;
$check$;

COMMIT;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;

-- 练习二　盘点给出绝对值，重复核对应改几行
BEGIN;
CREATE TEMP TABLE lesson09_count_sheet (
    bin_id integer PRIMARY KEY REFERENCES pick_bin (bin_id),
    counted integer NOT NULL CHECK (counted >= 0)
) ON COMMIT DROP;
INSERT INTO lesson09_count_sheet (bin_id, counted) VALUES (1, 6), (2, 8);

UPDATE pick_bin AS b SET remaining = c.counted
FROM lesson09_count_sheet AS c
WHERE b.bin_id = c.bin_id AND b.remaining IS DISTINCT FROM c.counted
RETURNING b.bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

UPDATE pick_bin AS b SET remaining = c.counted
FROM lesson09_count_sheet AS c
WHERE b.bin_id = c.bin_id AND b.remaining IS DISTINCT FROM c.counted
RETURNING b.bin_id, b.remaining;

SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;
COMMIT;

BEGIN;
DROP TABLE pg_temp.pick_bin;
COMMIT;

-- 综合练习　同一批打印单导入两遍，更正后怎样交账
BEGIN;
CREATE TEMP TABLE recap_desk (desk text PRIMARY KEY) ON COMMIT DROP;
CREATE TEMP TABLE recap_job (
    ref text PRIMARY KEY,
    desk text NOT NULL REFERENCES recap_desk(desk),
    copies integer NOT NULL CHECK (copies > 0)
) ON COMMIT DROP;
CREATE TEMP TABLE recap_upload (ref text, desk text, copies integer) ON COMMIT DROP;
INSERT INTO recap_desk VALUES ('A'), ('B'), ('C');
INSERT INTO recap_upload VALUES
    ('P01','A',2), ('P02','A',1), ('P03','B',4), ('P01','A',2);

SELECT ref, count(*) AS versions
FROM (SELECT DISTINCT ref, desk, copies FROM recap_upload) AS forms
GROUP BY ref
HAVING count(*) > 1
ORDER BY ref;

INSERT INTO recap_job (ref, desk, copies)
SELECT DISTINCT ref, desk, copies FROM recap_upload
ON CONFLICT (ref) DO NOTHING
RETURNING ref;

INSERT INTO recap_job (ref, desk, copies)
SELECT DISTINCT ref, desk, copies FROM recap_upload
ON CONFLICT (ref) DO NOTHING
RETURNING ref;

UPDATE recap_job SET copies = 2
WHERE ref = 'P03' AND copies = 4
RETURNING ref, old.copies AS before_copies, new.copies AS after_copies;

DELETE FROM recap_job WHERE ref = 'P02' AND desk = 'A' AND copies = 1
RETURNING ref, copies;

WITH totals AS (
    SELECT d.desk, count(j.ref) AS jobs,
           coalesce(sum(j.copies), 0) AS copies
    FROM recap_desk AS d
    LEFT JOIN recap_job AS j ON j.desk = d.desk
    GROUP BY d.desk
)
SELECT desk, jobs, copies,
       dense_rank() OVER (ORDER BY copies DESC) AS place
FROM totals
ORDER BY copies DESC, desk;

SAVEPOINT before_late_file;
INSERT INTO recap_job (ref, desk, copies)
SELECT DISTINCT ref, desk, copies FROM recap_upload
ON CONFLICT (ref) DO NOTHING
RETURNING ref, desk, copies;
ROLLBACK TO SAVEPOINT before_late_file;
SELECT ref, copies FROM recap_job ORDER BY ref;

ROLLBACK;
