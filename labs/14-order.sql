\set ON_ERROR_STOP on
-- 每次使用同一连接。整份练习在最后回滚，序列可能留一个空号。
BEGIN;
DO $lesson$
DECLARE
    new_id bigint;
    unit_price bigint;
BEGIN
    SELECT current_price_cents INTO STRICT unit_price FROM skus WHERE id = 103 FOR SHARE;
    INSERT INTO orders(customer_id, checkout_key, request_hash, total_cents)
    VALUES (1, 'chapter-14-' || txid_current(), 'one-cup', unit_price)
    RETURNING id INTO new_id;
    INSERT INTO order_items VALUES (new_id, 103, 1, unit_price);
    UPDATE inventory SET available_qty = available_qty - 1
    WHERE sku_id = 103 AND available_qty >= 1;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'SKU 103 缺货，整笔订单回滚';
    END IF;
    INSERT INTO stock_movements(sku_id, order_id, delta, reason)
    VALUES (103, new_id, -1, 'reserve');
    PERFORM set_config('course.demo_order', new_id::text, true);
END
$lesson$;
SELECT current_setting('course.demo_order')::bigint AS demo_order \gset
SELECT o.id, o.status, o.total_cents, b.available_qty
FROM orders o CROSS JOIN inventory b WHERE o.id = :demo_order AND b.sku_id = 103;

WITH cancelled AS (
    UPDATE orders SET status = 'cancelled'
    WHERE id = :demo_order AND status = 'pending_payment'
    RETURNING id
), released AS (
    INSERT INTO stock_movements(sku_id, order_id, delta, reason)
    SELECT i.sku_id, i.order_id, i.quantity, 'release'
    FROM cancelled c JOIN order_items i ON i.order_id = c.id
    RETURNING sku_id, delta
)
UPDATE inventory b SET available_qty = b.available_qty + r.delta
FROM released r WHERE b.sku_id = r.sku_id
RETURNING b.sku_id, b.available_qty;

-- 同一请求再次到达，守卫返回零行，后续动作也收不到明细。
UPDATE orders SET status = 'cancelled'
WHERE id = :demo_order AND status = 'pending_payment' RETURNING id;
SELECT order_id, sku_id, reason, delta FROM stock_movements
WHERE order_id = :demo_order ORDER BY id;
\ir ../sql/04-audit.sql
-- 旧导入出现的错误，用仅本会话可见的视图模拟数据。公共约束和记录不受影响。
SAVEPOINT duplicate_release;
CREATE TEMP VIEW inventory AS
SELECT sku_id, available_qty + CASE WHEN sku_id = 103 THEN 1 ELSE 0 END AS available_qty
FROM public.inventory;
CREATE TEMP VIEW stock_movements AS
SELECT id, sku_id, order_id, delta, reason, created_at FROM public.stock_movements
UNION ALL
SELECT -id, sku_id, order_id, delta, reason, created_at FROM public.stock_movements
WHERE order_id = :demo_order AND sku_id = 103 AND reason = 'release';
\echo '模拟重复释放：金额、余额仍相等，第三项应找到本单 releases = 2'
\ir ../sql/04-audit.sql
ROLLBACK TO duplicate_release;
ROLLBACK;
