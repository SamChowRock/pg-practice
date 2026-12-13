INSERT INTO customers (id, display_name) VALUES (1, '林舟'), (2, '陈禾'), (3, '周宁');
INSERT INTO products (id, name) VALUES (10, '咖啡豆'), (20, '手冲滤纸'), (30, '搪瓷杯');
INSERT INTO skus (id, product_id, sku_code, current_price_cents) VALUES
    (101, 10, 'BEAN-250', 3500), (102, 20, 'FILTER-100', 4000), (103, 30, 'CUP-WHITE', 2500);
INSERT INTO inventory (sku_id, available_qty) VALUES (101, 7), (102, 4), (103, 1);

INSERT INTO orders (id, customer_id, checkout_key, request_hash, status, total_cents, created_at, paid_at) VALUES
    (1001, 1, 'seed-1', 'import-1', 'paid', 10000, '2026-03-01 09:00+08', '2026-03-01 09:05+08'),
    (1002, 1, 'seed-2', 'import-2', 'pending_payment', 3500, '2026-03-02 10:00+08', NULL),
    (1003, 2, 'seed-3', 'import-3', 'cancelled', 4000, '2026-03-02 10:00+08', NULL);
INSERT INTO order_items (order_id, sku_id, quantity, unit_price_cents) VALUES
    (1001, 101, 2, 3000), (1001, 102, 1, 4000), (1002, 101, 1, 3500), (1003, 102, 1, 4000);

INSERT INTO stock_movements (sku_id, order_id, delta, reason, created_at) VALUES
    (101, NULL, 10, 'opening', '2026-02-28 09:00+08'), (102, NULL, 5, 'opening', '2026-02-28 09:00+08'),
    (103, NULL, 1, 'opening', '2026-02-28 09:00+08'), (101, 1001, -2, 'reserve', '2026-03-01 09:00+08'),
    (102, 1001, -1, 'reserve', '2026-03-01 09:00+08'), (101, 1002, -1, 'reserve', '2026-03-02 10:00+08'),
    (102, 1003, -1, 'reserve', '2026-03-02 10:00+08'), (102, 1003, 1, 'release', '2026-03-02 10:15+08');

INSERT INTO payment_attempts (order_id, provider, provider_ref, provider_status, amount_cents, applied_at) VALUES
    (1001, 'demo', 'tx-01', 'failed', 10000, NULL),
    (1001, 'demo', 'tx-02', 'failed', 10000, NULL),
    (1001, 'demo', 'tx-03', 'succeeded', 10000, '2026-03-01 09:05+08');

-- 固定样本 ID 之后，自动分配的 ID 从各表最后一行的下一个值起步。
DO $seed$
DECLARE
    t text;
    highest bigint;
BEGIN
    FOREACH t IN ARRAY ARRAY['customers', 'products', 'skus', 'orders'] LOOP
        EXECUTE format('SELECT max(id) FROM %I', t) INTO highest;
        PERFORM setval(pg_get_serial_sequence(t, 'id'), highest, true);
    END LOOP;
END
$seed$;
