-- 订单收据的只读接口。建表、授权和行策略作为同一次迁移交付。
CREATE TABLE public.course_order_receipts (
    id bigint PRIMARY KEY,
    buyer_id uuid NOT NULL REFERENCES auth.users (id),
    status text NOT NULL CHECK (status IN ('paid', 'pending_payment', 'cancelled')),
    total_cents bigint NOT NULL CHECK (total_cents >= 0)
);

CREATE INDEX course_order_receipts_buyer_id_order_id
    ON public.course_order_receipts (buyer_id, id);

ALTER TABLE public.course_order_receipts ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public.course_order_receipts
    FROM PUBLIC, anon, authenticated, service_role;
GRANT SELECT (id, status, total_cents) ON public.course_order_receipts TO authenticated;

CREATE POLICY read_own_receipts ON public.course_order_receipts
    FOR SELECT TO authenticated
    USING (buyer_id = (SELECT auth.uid()));
