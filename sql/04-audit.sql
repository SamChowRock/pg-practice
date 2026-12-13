-- 三份差异结果在健康状态都应返回 0 行。
SELECT o.id, o.total_cents AS recorded_cents,
       coalesce(sum(i.quantity::numeric * i.unit_price_cents), 0) AS item_cents
FROM orders o LEFT JOIN order_items i ON i.order_id = o.id
GROUP BY o.id
HAVING count(i.sku_id) = 0
    OR o.total_cents <> coalesce(sum(i.quantity::numeric * i.unit_price_cents), 0)
ORDER BY o.id;

WITH ledger AS (
    SELECT sku_id, sum(delta) AS ledger_qty FROM stock_movements GROUP BY sku_id
)
SELECT coalesce(b.sku_id, l.sku_id) AS sku_id, b.available_qty, coalesce(l.ledger_qty, 0) AS ledger_qty
FROM inventory b FULL JOIN ledger l USING (sku_id)
WHERE b.sku_id IS NULL OR b.available_qty <> coalesce(l.ledger_qty, 0)
ORDER BY 1;

SELECT i.order_id, i.sku_id, o.status, i.quantity,
       count(m.id) FILTER (WHERE m.reason = 'reserve') AS holds,
       count(m.id) FILTER (WHERE m.reason = 'release') AS releases
FROM order_items i
JOIN orders o ON o.id = i.order_id
LEFT JOIN stock_movements m ON (m.order_id, m.sku_id) = (i.order_id, i.sku_id)
GROUP BY i.order_id, i.sku_id, o.status, i.quantity
HAVING count(m.id) FILTER (WHERE m.reason = 'reserve') <> 1
    OR coalesce(sum(m.delta) FILTER (WHERE m.reason = 'reserve'), 0) <> -i.quantity
    OR count(m.id) FILTER (WHERE m.reason = 'release') <> CASE WHEN o.status = 'cancelled' THEN 1 ELSE 0 END
    OR coalesce(sum(m.delta) FILTER (WHERE m.reason = 'release'), 0)
       <> CASE WHEN o.status = 'cancelled' THEN i.quantity ELSE 0 END
ORDER BY i.order_id, i.sku_id;
