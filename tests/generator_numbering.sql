BEGIN;
SELECT meta.seed_history(date '2025-12-31',7,20,8,2);

-- Имитируем уже выданный номер ORD-1000000 и переход через 9 999 999.
ALTER SEQUENCE meta.seq_order_no RESTART WITH 1000000;
SELECT meta.create_orders(date '2026-01-01',1,timestamptz '2026-01-02 00:00+00');
ALTER SEQUENCE meta.seq_order_no RESTART WITH 9999999;
SELECT meta.create_orders(date '2026-01-01',2,timestamptz '2026-01-02 00:00+00');

DO $$
BEGIN
    IF (SELECT array_agg(order_no ORDER BY order_id)
        FROM erp.orders WHERE order_ts >= timestamptz '2026-01-01 00:00+00')
          IS DISTINCT FROM ARRAY['ORD-1000000','ORD-9999999','ORD-10000000']
       OR meta.format_number(7,5) <> '00007'
       OR meta.format_number(99999,5) <> '99999'
       OR meta.format_number(100000,5) <> '100000' THEN
        RAISE EXCEPTION 'Нарушено форматирование номера заказа или SKU';
    END IF;
    RAISE NOTICE 'PASS: номера заказов и SKU сохраняют цифры за пределами минимальной длины';
END $$;
ROLLBACK;
