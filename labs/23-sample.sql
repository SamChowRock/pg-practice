\set ON_ERROR_STOP on
CREATE SCHEMA IF NOT EXISTS course_perf;
DROP TABLE IF EXISTS course_perf.items, course_perf.orders, course_perf.buyers;
CREATE TABLE course_perf.buyers (id integer PRIMARY KEY);
INSERT INTO course_perf.buyers SELECT generate_series(1,1001);
CREATE TABLE course_perf.orders (
  id bigint PRIMARY KEY, customer_id integer NOT NULL REFERENCES course_perf.buyers,
  created_at timestamptz NOT NULL, status text NOT NULL, total_cents integer NOT NULL
);
INSERT INTO course_perf.orders
SELECT n, CASE WHEN n%2=0 THEN 1 ELSE 2+(n/2)%1000 END,
       timestamptz '2025-01-01 00:00+00' + (n/4)*interval '1 minute',
       CASE WHEN n%97=0 THEN 'pending' ELSE 'paid' END, 100+(n%10000)
FROM generate_series(1,200000) AS s(n);
VACUUM (ANALYZE) course_perf.orders;
ANALYZE course_perf.buyers;
SELECT count(*) AS orders, count(*) FILTER (WHERE customer_id=1) AS hot,
       count(*) FILTER (WHERE customer_id=42) AS regular FROM course_perf.orders;

-- One order line per sample order; frequent SKU 1 accounts for four out of five.
CREATE TABLE course_perf.items (order_id bigint PRIMARY KEY REFERENCES course_perf.orders,
 sku_id integer NOT NULL);
INSERT INTO course_perf.items SELECT id,CASE WHEN id%5<>0 THEN 1 ELSE 2+(id/5)%500 END
FROM course_perf.orders;
ANALYZE course_perf.items;
SELECT sku_id,count(*) FROM course_perf.items GROUP BY sku_id ORDER BY count(*) DESC,sku_id LIMIT 3;
