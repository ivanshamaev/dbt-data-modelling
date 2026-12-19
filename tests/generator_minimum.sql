-- В маленькой базе мягкие удаления не должны исчерпать всех покупателей.
SELECT meta.seed_history(date '2026-09-01',7,4,4,2);
DO $$
BEGIN
    FOR i IN 1..90 LOOP
        PERFORM meta.simulate_day(date '2026-09-01'+i);
    END LOOP;
    IF NOT EXISTS (SELECT FROM erp.customers WHERE deleted_at IS NULL)
       OR NOT EXISTS (SELECT FROM erp.customers WHERE deleted_at IS NOT NULL) THEN
        RAISE EXCEPTION 'Не проверено удаление с сохранением активного клиента';
    END IF;
    IF NOT EXISTS (
        SELECT FROM crm.promotions
        WHERE status='planned' AND starts_at > date '2026-09-01' + 90 + 7
    ) THEN
        RAISE EXCEPTION 'После исчерпания календаря seed нет запланированных акций';
    END IF;
    RAISE NOTICE 'PASS: 90 дней с четырьмя клиентами и четырьмя SKU';
END $$;
