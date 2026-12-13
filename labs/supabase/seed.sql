-- 先在这个练习项目的 Authentication 中创建并确认下面两个邮箱账号。
-- 标量子查询在账号缺失时返回 NULL，buyer_id 的非空约束会撤销整条插入。
WITH receipts (id, email, status, total_cents) AS (
    VALUES (1001, 'linzhou@example.com', 'paid', 10000),
           (1002, 'linzhou@example.com', 'pending_payment', 3500),
           (1003, 'chenhe@example.com', 'cancelled', 4000)
)
INSERT INTO public.course_order_receipts (id, buyer_id, status, total_cents)
SELECT r.id, (SELECT u.id FROM auth.users AS u WHERE u.email = r.email),
       r.status, r.total_cents
FROM receipts AS r
ON CONFLICT (id) DO UPDATE
SET buyer_id = EXCLUDED.buyer_id, status = EXCLUDED.status, total_cents = EXCLUDED.total_cents;
