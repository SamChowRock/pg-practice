-- 在项目根目录 source scripts/env.sh 后运行 psql -X -f labs/extensions-details.sql。
-- 这三项实验可在同一新连接依次执行，使用语句内数据和在事务末尾回滚的临时对象。
\set ON_ERROR_STOP on
\pset null '〔SQL 空值〕'

\echo A　店内编号与复用连接

WITH buyers(shop_id, buyer_id, name) AS (VALUES
    (7,1,'甲店老客'), (8,1,'乙店老客'), (8,2,'乙店新客')
), receipts(shop_id, receipt_id, buyer_id, cents) AS (VALUES
    (7,10,1,6000), (7,11,1,1000), (8,10,2,9000)
)
SELECT r.shop_id, r.receipt_id, b.name, r.cents
FROM receipts AS r
JOIN buyers AS b ON b.shop_id = r.shop_id AND b.buyer_id = r.buyer_id
ORDER BY r.shop_id, r.receipt_id;

WITH buyers(shop_id, buyer_id, name) AS (VALUES
    (7,1,'甲店老客'), (8,1,'乙店老客'), (8,2,'乙店新客')
), receipts(shop_id, receipt_id, buyer_id, cents) AS (VALUES
    (7,10,1,6000), (7,11,1,1000), (8,10,2,9000)
)
SELECT count(*) AS orders, count(DISTINCT receipt_id) AS local_numbers,
       count(DISTINCT (shop_id,receipt_id)) AS full_keys
FROM receipts;

BEGIN;
SELECT pg_backend_pid() AS session_id, set_config('course.tenant_id','7',true) AS first_shop;
COMMIT;
BEGIN;
SELECT pg_backend_pid() AS session_id,
       nullif(current_setting('course.tenant_id',true),'') IS NULL AS clear_before_second;
SELECT set_config('course.tenant_id','8',true) AS second_shop;
ROLLBACK;
SELECT nullif(current_setting('course.tenant_id',true),'') IS NULL AS clear_after_rollback;

\echo B　属性缺失与克数查询

WITH sample(id,attrs) AS (VALUES
    (1,'{}'::jsonb), (2,'{"weight_g":null}'::jsonb),
    (3,'{"weight_g":"100"}'::jsonb), (4,'{"weight_g":20}'::jsonb),
    (5,NULL::jsonb)
)
SELECT id, attrs IS NULL AS no_document, attrs ? 'weight_g' AS has_key,
       jsonb_typeof(attrs -> 'weight_g') AS value_kind,
       attrs ->> 'weight_g' AS as_text,
       CASE WHEN jsonb_typeof(attrs -> 'weight_g') = 'number'
            THEN (attrs ->> 'weight_g')::numeric END AS grams
FROM sample ORDER BY id;

BEGIN;
CREATE TEMP TABLE weight_spec (
    sku integer PRIMARY KEY,
    attrs jsonb NOT NULL CHECK (jsonb_typeof(attrs) = 'object'),
    CHECK (CASE WHEN NOT (attrs ? 'weight_g') THEN true
                WHEN jsonb_typeof(attrs -> 'weight_g') = 'number'
                    THEN (attrs ->> 'weight_g')::numeric > 0
                ELSE false END)
);
INSERT INTO weight_spec VALUES
    (101,'{"weight_g":20}'), (102,'{"weight_g":100}'), (103,'{}');
CREATE INDEX weight_spec_grams ON weight_spec (((attrs ->> 'weight_g')::numeric));
SELECT sku, (attrs ->> 'weight_g')::numeric AS grams
FROM weight_spec
WHERE (attrs ->> 'weight_g')::numeric BETWEEN 20 AND 80
ORDER BY grams, sku;

-- 放宽到一百克后同时命中 101、102。
SELECT sku FROM weight_spec
WHERE (attrs ->> 'weight_g')::numeric BETWEEN 20 AND 100
ORDER BY sku;

-- 在子事务内验证供应商传字符串的输入。其余错误继续报出。
DO $check$
BEGIN
    INSERT INTO weight_spec VALUES (104, '{"weight_g":"20"}');
    RAISE EXCEPTION '应当拒绝包装成字符串的重量';
EXCEPTION WHEN check_violation THEN
    RAISE NOTICE '预期的重量格式错误 %', SQLSTATE;
END
$check$;
ROLLBACK;

\echo D　三项盘点的两条变动

BEGIN;
CREATE TEMP TABLE bin_count (sku integer PRIMARY KEY, qty integer NOT NULL CHECK (qty >= 0));
CREATE TEMP TABLE bin_change (sku integer, was integer, now_qty integer);
INSERT INTO bin_count VALUES (101,2),(102,4),(103,1);
CREATE FUNCTION pg_temp.capture_bin_change() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO pg_temp.bin_change VALUES (NEW.sku, OLD.qty, NEW.qty);
    RETURN NEW;
END $$;
CREATE TRIGGER capture_qty AFTER UPDATE OF qty ON bin_count
FOR EACH ROW WHEN (OLD.qty IS DISTINCT FROM NEW.qty)
EXECUTE FUNCTION pg_temp.capture_bin_change();
SAVEPOINT before_sheet;
UPDATE bin_count AS b SET qty = s.qty
FROM (VALUES (101,1),(102,3),(103,1)) AS s(sku,qty)
WHERE s.sku = b.sku RETURNING b.sku, b.qty;
SELECT sku, was, now_qty FROM bin_change ORDER BY sku;
ROLLBACK TO before_sheet;
SELECT sku, qty FROM bin_count ORDER BY sku;
SELECT count(*) AS logged_after_rollback FROM bin_change;
ROLLBACK;
