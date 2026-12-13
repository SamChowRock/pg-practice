-- 第 05 章　GROUP BY 与聚合函数，给仓库写一张盘点表
-- 在课程库的同一连接中按顺序执行。

-- 八条流水压成一行
SELECT sku_id, reason, order_id, delta
FROM public.stock_movements
ORDER BY sku_id, created_at, id;

SELECT count(*) AS movements,
       count(order_id) AS movements_with_order,
       sum(delta) AS net_units,
       round(avg(delta), 2) AS mean_change,
       min(delta) AS smallest_change,
       max(delta) AS largest_change
FROM public.stock_movements;

-- 一行代表谁，由分组列决定
SELECT sku_id, count(*) AS movements, sum(delta) AS balance_units,
       min(delta) AS smallest_change, max(delta) AS largest_change
FROM public.stock_movements
GROUP BY sku_id
ORDER BY sku_id;

-- WHERE 筛流水，HAVING 筛汇总后的规格
SELECT sku_id, count(*) AS reserve_actions,
       sum(-delta::bigint) AS reserved_units
FROM public.stock_movements
WHERE reason = 'reserve'
GROUP BY sku_id
HAVING sum(-delta::bigint) >= 2
ORDER BY sku_id;

SELECT sku_id, sum(delta) AS balance_units,
       coalesce(sum(-delta::bigint) FILTER (WHERE reason = 'reserve'), 0) AS reserved_units,
       coalesce(sum(delta) FILTER (WHERE reason = 'release'), 0) AS released_units
FROM public.stock_movements
GROUP BY sku_id
ORDER BY sku_id;

-- 空值、零和根本没有这一组
SELECT count(*) AS trays, count(grams) AS weighed,
       sum(grams) AS known_grams, round(avg(grams), 1) AS mean_grams,
       min(grams) AS lightest, max(grams) AS heaviest
FROM (VALUES (NULL::integer), (0), (90)) AS weighing(grams);

SELECT count(*) AS restocks, sum(delta) AS restocked_units
FROM public.stock_movements
WHERE reason = 'restock';

SELECT sku_id, count(*) AS restocks, sum(delta) AS restocked_units
FROM public.stock_movements
WHERE reason = 'restock'
GROUP BY sku_id
ORDER BY sku_id;

SELECT s.id AS sku_id, count(m.id) AS restocks,
       coalesce(sum(m.delta), 0) AS restocked_units
FROM public.skus AS s
LEFT JOIN public.stock_movements AS m
  ON m.sku_id = s.id AND m.reason = 'restock'
GROUP BY s.id
ORDER BY s.id;

-- 平均每张订单拣几件，分母从哪里来
SELECT count(*) AS actions, count(DISTINCT order_id) AS orders_with_reserve,
       sum(-delta::bigint) AS units,
       round(avg(-delta::bigint), 2) AS units_per_action,
       round(sum(-delta::bigint) / nullif(count(DISTINCT order_id), 0), 2) AS units_per_order
FROM public.stock_movements
WHERE reason = 'reserve';

-- 练习一　找出发生过释放且净变动为零的订单
SELECT order_id, count(*) AS actions, sum(delta) AS net_units
FROM public.stock_movements
WHERE order_id IS NOT NULL
GROUP BY order_id
HAVING count(*) FILTER (WHERE reason = 'release') > 0
   AND sum(delta) = 0
ORDER BY order_id;

-- 练习二　给每种规格算按件数计的取消比例
SELECT s.id AS sku_id,
       coalesce(sum(i.quantity), 0) AS ordered_units,
       coalesce(sum(i.quantity) FILTER (WHERE o.status = 'cancelled'), 0) AS cancelled_units,
       round(100.0 * coalesce(sum(i.quantity) FILTER (WHERE o.status = 'cancelled'), 0)
             / nullif(sum(i.quantity), 0), 1) AS cancelled_pct
FROM public.skus AS s
LEFT JOIN public.order_items AS i ON i.sku_id = s.id
LEFT JOIN public.orders AS o ON o.id = i.order_id
GROUP BY s.id
ORDER BY s.id;
