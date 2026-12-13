-- 第 10 章　读 JOIN 执行计划，解释数据库怎样找到配对
-- 在课程库的同一连接中按顺序执行。

-- 先建一个可以心算的分拣场
BEGIN;

CREATE TEMP TABLE join_routes (
    route_id integer PRIMARY KEY,
    route_name text NOT NULL
) ON COMMIT DROP;

CREATE TEMP TABLE join_parcels (
    parcel_id integer PRIMARY KEY,
    route_id integer NOT NULL,
    weight_g integer NOT NULL
) ON COMMIT DROP;

INSERT INTO join_routes (route_id, route_name)
SELECT n, '线路-' || n
FROM generate_series(1, 3000) AS g(n);

INSERT INTO join_parcels (parcel_id, route_id, weight_g)
SELECT (r - 1) * 8 + s, r, 100 + s
FROM generate_series(1, 3000) AS routes(r)
CROSS JOIN generate_series(1, 8) AS seq(s)
ORDER BY r, s;

ANALYZE join_routes;
ANALYZE join_parcels;

SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id
WHERE r.route_id BETWEEN 41 AND 43;

-- 没有包裹线路索引时，先把三条线路装进哈希表
EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id
WHERE r.route_id BETWEEN 41 AND 43;

-- 建一个索引，沿着 Nested Loop 的三个循环走一遍
CREATE INDEX join_parcels_route ON join_parcels (route_id);

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id
WHERE r.route_id BETWEEN 41 AND 43;

-- 换成全网日结，再认识 Hash Join 与 Merge Join
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id;

SAVEPOINT compare_merge;
SET LOCAL enable_hashjoin = off;
SET LOCAL enable_nestloop = off;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id;

ROLLBACK TO SAVEPOINT compare_merge;

-- 热门线路突然多了四千件，从第一处估错的节点查起
SAVEPOINT before_rush;

INSERT INTO join_parcels (parcel_id, route_id, weight_g)
SELECT 24000 + n, 42, 200
FROM generate_series(1, 4000) AS g(n);

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT r.route_name, p.weight_g
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id
WHERE r.route_id = 42;

ANALYZE join_parcels;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT r.route_name, p.weight_g
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id
WHERE r.route_id = 42;

SELECT p.route_id, count(*) AS parcels, sum(p.weight_g) AS grams
FROM join_parcels AS p
WHERE p.route_id IN (41, 42)
GROUP BY p.route_id
ORDER BY p.route_id;

ROLLBACK TO SAVEPOINT before_rush;
ANALYZE join_parcels;

-- 动手一　给不存在的线路出具零件数回执
WITH requested(route_id) AS (VALUES (2999), (3000), (3001))
SELECT q.route_id, count(p.parcel_id) AS parcels,
       coalesce(sum(p.weight_g), 0) AS grams
FROM requested AS q
LEFT JOIN join_parcels AS p ON p.route_id = q.route_id
GROUP BY q.route_id
ORDER BY q.route_id;

-- 动手二　每条线路只交出编号最大的两件
SELECT r.route_id, newest.parcel_id
FROM join_routes AS r
JOIN LATERAL (
    SELECT p.parcel_id
    FROM join_parcels AS p
    WHERE p.route_id = r.route_id
    ORDER BY p.parcel_id DESC
    LIMIT 2
) AS newest ON true
WHERE r.route_id BETWEEN 41 AND 42
ORDER BY r.route_id, newest.parcel_id DESC;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT r.route_id, newest.parcel_id
FROM join_routes AS r
JOIN LATERAL (
    SELECT p.parcel_id
    FROM join_parcels AS p
    WHERE p.route_id = r.route_id
    ORDER BY p.parcel_id DESC
    LIMIT 2
) AS newest ON true
WHERE r.route_id BETWEEN 41 AND 42
ORDER BY r.route_id, newest.parcel_id DESC;

CREATE INDEX join_parcels_latest ON join_parcels (route_id, parcel_id DESC);

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT r.route_id, newest.parcel_id
FROM join_routes AS r
JOIN LATERAL (
    SELECT p.parcel_id
    FROM join_parcels AS p
    WHERE p.route_id = r.route_id
    ORDER BY p.parcel_id DESC
    LIMIT 2
) AS newest ON true
WHERE r.route_id BETWEEN 41 AND 42
ORDER BY r.route_id, newest.parcel_id DESC;

-- 动手三　怎样识别一条看似省时的错误改写
WITH correct AS (
    SELECT r.route_id, p.parcel_id
    FROM join_routes AS r JOIN join_parcels AS p ON p.route_id = r.route_id
    WHERE r.route_id BETWEEN 41 AND 43
), proposed AS (
    SELECT r.route_id, p.parcel_id
    FROM join_routes AS r JOIN join_parcels AS p ON p.parcel_id = r.route_id
    WHERE r.route_id BETWEEN 41 AND 43
)
SELECT 'missing' AS difference, count(*) AS pairs
FROM (SELECT * FROM correct EXCEPT ALL SELECT * FROM proposed) AS m
UNION ALL
SELECT 'unexpected', count(*)
FROM (SELECT * FROM proposed EXCEPT ALL SELECT * FROM correct) AS u
ORDER BY difference;

ROLLBACK;
