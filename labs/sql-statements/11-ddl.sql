-- 第 11 章　CREATE TABLE 与 ALTER TABLE 为门店价签定规则
-- 在课程库的同一连接中按顺序执行。

-- 从一张空表开始
BEGIN;

CREATE TEMP TABLE lesson07_shop (
    shop_code text PRIMARY KEY,
    shop_name text NOT NULL
) ON COMMIT DROP;

SELECT count(*) AS shops_before_insert FROM lesson07_shop;

INSERT INTO lesson07_shop (shop_code, shop_name)
VALUES ('N', '北店'), ('S', '南店');

CREATE TEMP TABLE lesson07_tag (
    tag_id integer PRIMARY KEY,
    shop_code text NOT NULL REFERENCES lesson07_shop (shop_code) ON DELETE RESTRICT,
    sku text NOT NULL,
    price_cents integer NOT NULL,
    effective_from date NOT NULL,
    is_visible boolean NOT NULL DEFAULT true,
    print_ref text UNIQUE,
    CONSTRAINT lesson07_one_tag UNIQUE (shop_code, sku),
    CONSTRAINT lesson07_positive_price CHECK (price_cents > 0)
) ON COMMIT DROP;

-- 把三张价签代入规则
INSERT INTO lesson07_tag
    (tag_id, shop_code, sku, price_cents, effective_from, is_visible, print_ref)
VALUES
    (101, 'N', 'T01', 1290, DATE '2026-03-01', DEFAULT, 'QR-17'),
    (102, 'S', 'T01', 1390, DATE '2026-03-01', false,   NULL),
    (103, 'S', 'B02',  490, DATE '2026-03-02', DEFAULT, NULL);

SELECT tag_id, shop_code, sku, price_cents, is_visible, print_ref
FROM lesson07_tag
ORDER BY tag_id;

SELECT cents, cents > 0 AS positive_test, cents IS NOT NULL AS supplied
FROM (VALUES (1, 199), (2, 0), (3, NULL::integer)) AS sample(n, cents)
ORDER BY n;

-- 已经有三行，再给价签增加复核周期
ALTER TABLE lesson07_tag ADD COLUMN review_days integer;
ALTER TABLE lesson07_tag ALTER COLUMN review_days SET DEFAULT 7;

INSERT INTO lesson07_tag (tag_id, shop_code, sku, price_cents, effective_from)
VALUES (104, 'N', 'B02', 490, DATE '2026-03-03');

SELECT tag_id, review_days FROM lesson07_tag ORDER BY tag_id;

UPDATE lesson07_tag SET review_days = 14 WHERE review_days IS NULL;

ALTER TABLE lesson07_tag
    ADD CONSTRAINT lesson07_review_range CHECK (review_days BETWEEN 1 AND 30);
ALTER TABLE lesson07_tag ALTER COLUMN review_days SET NOT NULL;

SELECT review_days, count(*) AS tag_count
FROM lesson07_tag
GROUP BY review_days
ORDER BY review_days;

-- 练习一　同一张价签能否进入两个打印批次
CREATE TEMP TABLE lesson07_print_line (
    batch_no text NOT NULL,
    tag_id integer NOT NULL REFERENCES lesson07_tag (tag_id) ON DELETE RESTRICT,
    copies integer NOT NULL DEFAULT 1 CHECK (copies BETWEEN 1 AND 3),
    PRIMARY KEY (batch_no, tag_id)
) ON COMMIT DROP;

INSERT INTO lesson07_print_line (batch_no, tag_id, copies)
VALUES ('P1', 101, 2), ('P1', 102, DEFAULT), ('P2', 101, DEFAULT);

SELECT batch_no, count(*) AS kinds, sum(copies) AS sheets
FROM lesson07_print_line
GROUP BY batch_no
ORDER BY batch_no;

-- 练习二　可空备注怎样拒绝空字符串
ALTER TABLE lesson07_tag ADD COLUMN display_note text;
ALTER TABLE lesson07_tag
    ADD CONSTRAINT lesson07_note_length CHECK (char_length(display_note) BETWEEN 1 AND 20);

UPDATE lesson07_tag SET display_note = '收银台右侧' WHERE tag_id = 101;

SELECT count(*) AS tags, count(display_note) AS notes,
       max(char_length(display_note)) AS longest_note
FROM lesson07_tag;

-- 删除一行、一列、整表数据或表定义
DELETE FROM pg_temp.lesson07_tag WHERE tag_id = 104 RETURNING tag_id;
SELECT count(*) AS remaining_tags FROM lesson07_tag;

ALTER TABLE pg_temp.lesson07_tag DROP COLUMN display_note;
SELECT count(*) AS tags_after_dropping_column FROM lesson07_tag;

TRUNCATE TABLE pg_temp.lesson07_print_line, pg_temp.lesson07_tag;
SELECT count(*) AS tags_after_truncate FROM lesson07_tag;

DROP TABLE pg_temp.lesson07_print_line;
DROP TABLE pg_temp.lesson07_tag;
DROP TABLE pg_temp.lesson07_shop;
COMMIT;
