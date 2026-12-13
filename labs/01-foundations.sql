-- 从项目根目录载入环境后，用 psql -X -f 运行本文件。

\set ON_ERROR_STOP on

SET TIME ZONE 'Asia/Shanghai';

\echo 20　连接 PostgreSQL，核对会话与练习库

SELECT current_database() AS db, current_user AS login,
       current_schema() AS schema_name, inet_server_port() AS port;

SET TIME ZONE 'Asia/Shanghai';
SELECT id, display_name FROM public.customers ORDER BY id;

\echo 21　建表，用类型和约束表达规则

CREATE TEMP TABLE pickup (
    id integer PRIMARY KEY,
    ticket text NOT NULL UNIQUE,
    confirmed boolean NOT NULL DEFAULT false,
    business_day date NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TEMP TABLE pickup_line (
    pickup_id integer REFERENCES pickup(id),
    line_no integer,
    quantity integer NOT NULL CHECK (quantity > 0),
    discount_rate numeric(5,4) NOT NULL DEFAULT 0
        CHECK (discount_rate BETWEEN 0 AND 1),
    PRIMARY KEY (pickup_id, line_no)
);
ALTER TABLE pickup ADD COLUMN note text;
INSERT INTO pickup (id, ticket, business_day)
VALUES (1, 'P-01', DATE '2026-03-01');
INSERT INTO pickup_line (pickup_id, line_no, quantity) VALUES (1,1,2);
SELECT ticket, confirmed, business_day, note IS NULL AS no_note FROM pickup;

DO $$ BEGIN

  INSERT INTO pickup_line (pickup_id,line_no,quantity) VALUES (1,2,0);

  RAISE EXCEPTION '预期出现约束错误';

EXCEPTION WHEN SQLSTATE '23514' THEN RAISE NOTICE '预期错误 %', SQLSTATE;

END $$;

DO $$ BEGIN

  INSERT INTO pickup_line (pickup_id,line_no,quantity) VALUES (1,2,NULL);

  RAISE EXCEPTION '预期出现约束错误';

EXCEPTION WHEN SQLSTATE '23502' THEN RAISE NOTICE '预期错误 %', SQLSTATE;

END $$;

DO $$ BEGIN

  INSERT INTO pickup (id,ticket,business_day) VALUES (2,'P-01',DATE '2026-03-02');

  RAISE EXCEPTION '预期出现约束错误';

EXCEPTION WHEN SQLSTATE '23505' THEN RAISE NOTICE '预期错误 %', SQLSTATE;

END $$;

DO $$ BEGIN

  INSERT INTO pickup_line (pickup_id,line_no,quantity) VALUES (999,1,1);

  RAISE EXCEPTION '预期出现约束错误';

EXCEPTION WHEN SQLSTATE '23503' THEN RAISE NOTICE '预期错误 %', SQLSTATE;

END $$;

\echo 22　单表查询、空值与排序

SET TIME ZONE 'Asia/Shanghai';
SELECT id AS order_no, created_at
FROM public.orders
WHERE customer_id = 1
  AND status = 'pending_payment'
  AND created_at >= TIMESTAMPTZ '2026-03-01 00:00:00+08'
  AND created_at <  TIMESTAMPTZ '2026-04-01 00:00:00+08'
ORDER BY created_at DESC, id DESC
LIMIT 10;

SELECT id, status, paid_at IS NULL AS lacks_payment_time,
       CASE WHEN paid_at IS NULL THEN '无付款时间'
            ELSE '有付款时间' END AS payment_note
FROM public.orders
ORDER BY created_at DESC, id DESC;

SELECT DISTINCT customer_id FROM public.orders ORDER BY customer_id;
SELECT id, display_name FROM public.customers WHERE display_name LIKE '林%';

SELECT t FROM (VALUES
  (TIMESTAMPTZ '2026-03-01 00:00+08'),
  (TIMESTAMPTZ '2026-03-31 23:59:59.999999+08'),
  (TIMESTAMPTZ '2026-04-01 00:00+08')
) AS sample(t)
WHERE t >= TIMESTAMPTZ '2026-03-01 00:00+08'
  AND t <  TIMESTAMPTZ '2026-04-01 00:00+08' ORDER BY t;

\echo 23　增删改，提交与回滚

CREATE TEMP TABLE recount (
    slot integer PRIMARY KEY,
    qty integer NOT NULL CHECK (qty >= 0)
);
INSERT INTO recount (slot, qty) VALUES (1,5),(2,2)
RETURNING slot, qty;

BEGIN;
UPDATE recount SET qty = qty + 1 WHERE slot = 1 RETURNING slot, qty;
DO $$ BEGIN
    UPDATE recount SET qty = qty - 3 WHERE slot = 2;
    RAISE EXCEPTION '预期负数触发约束错误';
EXCEPTION WHEN check_violation THEN RAISE NOTICE '预期错误 %', SQLSTATE;
END $$;
ROLLBACK;
SELECT slot, qty FROM recount ORDER BY slot;

BEGIN;
UPDATE recount SET qty = qty + 1 WHERE slot = 1 RETURNING qty;
UPDATE recount SET qty = qty - 1 WHERE slot = 2 RETURNING qty;
COMMIT;
SELECT slot, qty FROM recount ORDER BY slot;
BEGIN;
DELETE FROM recount WHERE slot = 2 RETURNING slot, qty;
SELECT count(*) FROM recount;
ROLLBACK;
SELECT count(*) FROM recount;

DROP TABLE pg_temp.pickup_line, pg_temp.pickup, pg_temp.recount;
