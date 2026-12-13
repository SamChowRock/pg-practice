-- Synthetic saved customer request; order number comes from the database.
BEGIN;
INSERT INTO orders(customer_id, checkout_key, request_hash, total_cents)
VALUES (3, 'lab-filter-1', 'fixture-filter-102-qty-1', 4000) RETURNING id AS new_order \gset
INSERT INTO order_items VALUES (:new_order, 102, 1, 4000);
UPDATE inventory SET available_qty = available_qty - 1 WHERE sku_id = 102;
INSERT INTO stock_movements (sku_id, order_id, delta, reason) VALUES (102, :new_order, -1, 'reserve');
COMMIT;
