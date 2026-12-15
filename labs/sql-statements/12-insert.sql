-- 第 12 章　INSERT 登记收货，处理重复输入
-- 在课程库的同一连接中按顺序执行。

-- 把第一张收货单对齐到列
BEGIN;

CREATE TEMP TABLE lesson08_receipt (
    receipt_no text PRIMARY KEY,
    sku text NOT NULL,
    units integer NOT NULL CHECK (units > 0),
    pack_kind text DEFAULT '整箱' CHECK (pack_kind IN ('整箱', '拆零'))
) ON COMMIT DROP;

INSERT INTO lesson08_receipt (receipt_no, sku, units)
VALUES ('R10', 'CUP', 4)
RETURNING receipt_no, sku, units, pack_kind;

-- 一次写三行，分别试默认值和空值
INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
VALUES
    ('R11', 'CUP', 3, DEFAULT),
    ('R12', 'TEA', 2, NULL),
    ('R13', 'TEA', 1, '拆零')
RETURNING receipt_no, units, pack_kind;

SELECT receipt_no, sku, units, pack_kind
FROM lesson08_receipt
ORDER BY receipt_no;

-- INSERT … SELECT 让查询提供输入
CREATE TEMP TABLE lesson08_inbox (
    line_no integer PRIMARY KEY,
    receipt_no text NOT NULL,
    sku text NOT NULL,
    units integer NOT NULL,
    pack_kind text,
    verified boolean NOT NULL
) ON COMMIT DROP;

INSERT INTO lesson08_inbox (line_no, receipt_no, sku, units, pack_kind, verified)
VALUES
    (1, 'R14', 'CUP', 5, '整箱', true),
    (2, 'R15', 'CUP', 8, '整箱', false),
    (3, 'R16', 'TEA', 6, NULL,   true);

SELECT receipt_no, sku, units, pack_kind
FROM lesson08_inbox
WHERE verified
ORDER BY line_no;

INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
SELECT receipt_no, sku, units, pack_kind
FROM lesson08_inbox
WHERE verified
RETURNING receipt_no, units;

SELECT sku, count(*) AS receipts, sum(units) AS received
FROM lesson08_receipt
GROUP BY sku
ORDER BY sku;

-- ON CONFLICT DO NOTHING 处理已登记的单号
INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
SELECT receipt_no, sku, units, pack_kind
FROM lesson08_inbox
WHERE verified
ON CONFLICT (receipt_no) DO NOTHING
RETURNING receipt_no;

INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
VALUES ('R10', 'CUP', 99, '整箱'), ('R17', 'TEA', 2, '整箱')
ON CONFLICT (receipt_no) DO NOTHING
RETURNING receipt_no, units;

SELECT receipt_no, units
FROM lesson08_receipt
WHERE receipt_no IN ('R10', 'R17')
ORDER BY receipt_no;

SELECT receipt_no, count(*) AS reports, count(DISTINCT units) AS quantities
FROM (VALUES ('R19', 5), ('R19', 8), ('R20', 3), ('R20', 3)) AS s(receipt_no, units)
GROUP BY receipt_no
ORDER BY receipt_no;

-- ON CONFLICT DO UPDATE 用新版本替换补货下限
CREATE TEMP TABLE lesson08_rule (
    sku text PRIMARY KEY,
    min_qty integer NOT NULL CHECK (min_qty >= 0),
    revision integer NOT NULL CHECK (revision > 0)
) ON COMMIT DROP;

INSERT INTO lesson08_rule (sku, min_qty, revision) VALUES ('CUP', 6, 1);

INSERT INTO lesson08_rule AS kept (sku, min_qty, revision)
VALUES ('CUP', 10, 2), ('TEA', 4, 1)
ON CONFLICT (sku) DO UPDATE
SET min_qty = EXCLUDED.min_qty,
    revision = EXCLUDED.revision
WHERE EXCLUDED.revision > kept.revision
RETURNING sku, min_qty, revision;

INSERT INTO lesson08_rule AS kept (sku, min_qty, revision)
VALUES ('CUP', 30, 1), ('TEA', 4, 1)
ON CONFLICT (sku) DO UPDATE
SET min_qty = EXCLUDED.min_qty,
    revision = EXCLUDED.revision
WHERE EXCLUDED.revision > kept.revision
RETURNING sku, min_qty, revision;

-- 练习一　从三张来单中挑出真正的新单
CREATE TEMP TABLE lesson08_recheck (
    receipt_no text PRIMARY KEY,
    sku text NOT NULL,
    units integer NOT NULL,
    pack_kind text
) ON COMMIT DROP;

INSERT INTO lesson08_recheck (receipt_no, sku, units, pack_kind)
VALUES ('R11', 'CUP', 30, '整箱'),
       ('R12', 'TEA',  2, NULL),
       ('R18', 'TEA',  3, '拆零');

SELECT s.receipt_no, s.units AS submitted, r.units AS recorded,
       CASE WHEN r.receipt_no IS NULL THEN '新单'
            WHEN ROW(s.sku, s.units, s.pack_kind)
                  IS DISTINCT FROM ROW(r.sku, r.units, r.pack_kind)
                THEN '同号内容冲突'
            ELSE '相同重发'
       END AS decision
FROM lesson08_recheck AS s
LEFT JOIN lesson08_receipt AS r ON r.receipt_no = s.receipt_no
ORDER BY s.receipt_no;

INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
SELECT s.receipt_no, s.sku, s.units, s.pack_kind
FROM lesson08_recheck AS s
WHERE NOT EXISTS (
    SELECT 1 FROM lesson08_receipt AS r WHERE r.receipt_no = s.receipt_no
)
RETURNING receipt_no, units;

SELECT sku, count(*) AS receipts, sum(units) AS received
FROM lesson08_receipt
GROUP BY sku
ORDER BY sku;

-- 练习二　同一批里一个货号出现两次
CREATE TEMP TABLE lesson08_rule_feed (
    sku text NOT NULL,
    min_qty integer NOT NULL,
    revision integer NOT NULL,
    PRIMARY KEY (sku, revision)
) ON COMMIT DROP;

INSERT INTO lesson08_rule_feed (sku, min_qty, revision)
VALUES ('CUP', 12, 3), ('CUP', 11, 4), ('TEA', 4, 1), ('JAR', 2, 1);

WITH latest AS (
    SELECT DISTINCT ON (sku) sku, min_qty, revision
    FROM lesson08_rule_feed
    ORDER BY sku, revision DESC
)
INSERT INTO lesson08_rule AS kept (sku, min_qty, revision)
SELECT sku, min_qty, revision FROM latest
ON CONFLICT (sku) DO UPDATE
SET min_qty = EXCLUDED.min_qty,
    revision = EXCLUDED.revision
WHERE EXCLUDED.revision > kept.revision
RETURNING sku, min_qty, revision;

SELECT sku, min_qty, revision FROM lesson08_rule ORDER BY sku;

COMMIT;
