-- PostgreSQL 18，项目根目录执行 psql -X -f labs/extensions.sql
\set ON_ERROR_STOP on
\echo 'A · 事务上下文、复合键与行策略'
BEGIN;
SELECT set_config('course.tenant_id','7',true) AS request_tenant;
COMMIT;
SELECT nullif(current_setting('course.tenant_id',true),'') IS NULL AS cleared;

BEGIN;
CREATE ROLE ext_course_shop_reader NOLOGIN NOSUPERUSER NOBYPASSRLS;
CREATE SCHEMA ext_tenant_demo;
CREATE TABLE ext_tenant_demo.customer (
    shop_id int, id int, name text NOT NULL, PRIMARY KEY (shop_id,id)
);
CREATE TABLE ext_tenant_demo.receipt (
    shop_id int, id int, buyer_id int NOT NULL, PRIMARY KEY (shop_id,id),
    FOREIGN KEY (shop_id,buyer_id) REFERENCES ext_tenant_demo.customer(shop_id,id)
);
INSERT INTO ext_tenant_demo.customer VALUES (7,1,'甲店老客'),(8,1,'乙店老客'),(8,2,'乙店新客');
INSERT INTO ext_tenant_demo.receipt VALUES (7,10,1),(8,10,2);
DO $$ BEGIN
    INSERT INTO ext_tenant_demo.receipt VALUES (7,11,2);
    RAISE EXCEPTION '预期跨店外键失败';
EXCEPTION WHEN foreign_key_violation THEN RAISE NOTICE '跨店引用被拒绝 %', SQLSTATE;
END $$;
ALTER TABLE ext_tenant_demo.receipt ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_read ON ext_tenant_demo.receipt FOR SELECT TO ext_course_shop_reader
USING (shop_id = nullif(current_setting('course.tenant_id',true),'')::int);
GRANT USAGE ON SCHEMA ext_tenant_demo TO ext_course_shop_reader;
GRANT SELECT ON ext_tenant_demo.receipt TO ext_course_shop_reader;
SET LOCAL ROLE ext_course_shop_reader;
SELECT count(*) AS without_context FROM ext_tenant_demo.receipt;
SELECT set_config('course.tenant_id','7',true);
SELECT shop_id,id,buyer_id FROM ext_tenant_demo.receipt;
SELECT has_table_privilege(current_user,'ext_tenant_demo.receipt','UPDATE') AS can_update,
       has_table_privilege(current_user,'ext_tenant_demo.customer','SELECT') AS can_read_customers;
ROLLBACK;

\echo 'B · 同一组选品数据，三类谓词'
BEGIN;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE TEMP TABLE ext_sku (id int, label text, attrs jsonb NOT NULL CHECK(jsonb_typeof(attrs)='object'));
INSERT INTO ext_sku
SELECT n, CASE WHEN n % 1000 = 0 THEN 'ceramic-dripper-' ELSE 'paper-filter-' END || n,
       jsonb_build_object('material',CASE WHEN n%1000=0 THEN 'ceramic' ELSE 'paper' END)
FROM generate_series(1,20000) n;
CREATE INDEX ext_attr_idx ON ext_sku USING gin(attrs jsonb_path_ops);
CREATE INDEX ext_label_idx ON ext_sku USING gin(label gin_trgm_ops);
ANALYZE ext_sku;
SELECT count(*) AS ceramic FROM ext_sku WHERE attrs @> '{"material":"ceramic"}';
EXPLAIN (ANALYZE,BUFFERS) SELECT id FROM ext_sku WHERE attrs @> '{"material":"ceramic"}';
SELECT count(*) AS name_matches FROM ext_sku WHERE label ILIKE '%dripper%';
EXPLAIN (ANALYZE,BUFFERS) SELECT id FROM ext_sku WHERE label ILIKE '%dripper%';
CREATE TEMP TABLE ext_flow AS
SELECT n AS id, TIMESTAMPTZ '2026-03-01 00:00+08' + n * interval '1 second' AS occurred_at
FROM generate_series(1,100000) n ORDER BY n;
CREATE INDEX ext_flow_time ON ext_flow USING brin(occurred_at) WITH (pages_per_range=8);
ANALYZE ext_flow;
SELECT count(*) AS events FROM ext_flow WHERE occurred_at >= TIMESTAMPTZ '2026-03-01 12:00+08'
AND occurred_at < TIMESTAMPTZ '2026-03-01 12:01+08';
EXPLAIN (ANALYZE,BUFFERS) SELECT id FROM ext_flow
WHERE occurred_at >= TIMESTAMPTZ '2026-03-01 12:00+08'
AND occurred_at < TIMESTAMPTZ '2026-03-01 12:01+08';
ROLLBACK;

\echo 'C · 增量汇总、补记与重复投递'
BEGIN;
CREATE TEMP TABLE ext_batch(event_id int PRIMARY KEY, occurred_at timestamptz, delta_cents bigint);
CREATE TEMP TABLE ext_seen(event_id int PRIMARY KEY);
CREATE TEMP TABLE ext_day(day date PRIMARY KEY, net_cents bigint NOT NULL);
INSERT INTO ext_batch VALUES (41,'2026-03-01 23:59+08',10000),(42,'2026-03-02 00:01+08',4000);
CREATE FUNCTION pg_temp.apply_batch() RETURNS void LANGUAGE SQL AS $$
    WITH accepted AS (
        INSERT INTO ext_seen SELECT event_id FROM ext_batch
        ON CONFLICT DO NOTHING RETURNING event_id
    ), totals AS (
        SELECT (b.occurred_at AT TIME ZONE 'Asia/Shanghai')::date AS day, sum(b.delta_cents) AS cents
        FROM ext_batch b JOIN accepted USING(event_id) GROUP BY 1
    )
    INSERT INTO ext_day SELECT day,cents FROM totals
    ON CONFLICT(day) DO UPDATE SET net_cents=ext_day.net_cents+excluded.net_cents
$$;
SELECT pg_temp.apply_batch();
SELECT pg_temp.apply_batch();
SELECT * FROM ext_day ORDER BY day;
INSERT INTO ext_batch VALUES (43,'2026-03-01 23:59:30+08',-500);
SELECT pg_temp.apply_batch();
SELECT * FROM ext_day ORDER BY day;
SELECT count(*) AS applied_events FROM ext_seen;
ROLLBACK;

\echo 'D · 余量检查、原子扣减与流水'
BEGIN;
CREATE TEMP TABLE ext_balance(sku int PRIMARY KEY, qty int NOT NULL CHECK(qty>=0));
CREATE TEMP TABLE ext_entry(sku int, before_qty int, after_qty int, delta int);
INSERT INTO ext_balance VALUES (101,2);
CREATE FUNCTION pg_temp.log_balance() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    INSERT INTO ext_entry VALUES (NEW.sku, OLD.qty, NEW.qty, NEW.qty-OLD.qty);
    RETURN NEW;
END $$;
CREATE TRIGGER log_change AFTER UPDATE OF qty ON ext_balance
FOR EACH ROW WHEN (OLD.qty IS DISTINCT FROM NEW.qty) EXECUTE FUNCTION pg_temp.log_balance();
CREATE FUNCTION pg_temp.reserve(p_sku int, p_count int) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
    IF p_count IS NULL OR p_count <= 0 THEN
        RAISE EXCEPTION '申请数量必须为正' USING ERRCODE='22023';
    END IF;
    UPDATE ext_balance SET qty=qty-p_count WHERE sku=p_sku AND qty>=p_count;
    RETURN FOUND;
END $$;
SELECT pg_temp.reserve(101,1) AS first_reservation;
SELECT pg_temp.reserve(101,2) AS insufficient;
UPDATE ext_balance SET qty=3 WHERE sku=101;
DO $$ BEGIN
    UPDATE ext_balance SET qty=-1 WHERE sku=101;
    RAISE EXCEPTION '预期负余量被拒绝';
EXCEPTION WHEN check_violation THEN RAISE NOTICE '负余量被拒绝 %',SQLSTATE;
END $$;
SELECT * FROM ext_entry ORDER BY before_qty DESC;
SELECT qty FROM ext_balance WHERE sku=101;
ROLLBACK;
