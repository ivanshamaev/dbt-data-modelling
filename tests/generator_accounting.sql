-- Только временная БД генератора. Контроль отката и закрытия операционного дня.
SET timezone='UTC';
SELECT meta.seed_history('2026-03-01',21,100,24,65);
CREATE TEMP TABLE seq_before AS
SELECT sequencename,last_value FROM pg_sequences WHERE schemaname='meta';
BEGIN;
SELECT meta.seed_history('2026-03-01',7,4,4,1);
ROLLBACK;
DO $$
BEGIN
    IF EXISTS (SELECT FROM seq_before b FULL JOIN
        (SELECT sequencename,last_value FROM pg_sequences WHERE schemaname='meta') s USING(sequencename)
        WHERE b.last_value IS DISTINCT FROM s.last_value) THEN
        RAISE EXCEPTION 'Откат seed изменил последовательности';
    END IF;
    RAISE NOTICE 'PASS: откат seed сохраняет последовательности ERP и CRM';
END $$;

-- Отмена за секунду до синхронизации, одновременно с ней и через секунду.
BEGIN;
CREATE TEMP TABLE sample AS
SELECT order_id, row_number() OVER (ORDER BY order_id) AS n
FROM (SELECT order_id FROM meta.order_promotions ORDER BY order_id LIMIT 3) a;
DELETE FROM crm.promo_participation c USING erp.orders o, sample s
WHERE o.order_id=s.order_id AND o.order_no=c.order_no;
UPDATE erp.orders o SET status='cancelled', cancelled_at=p.sync_due+(s.n-2)*interval '1 second'
FROM meta.order_promotions p JOIN sample s USING(order_id) WHERE o.order_id=s.order_id;
DO $$
DECLARE cutoff timestamptz := '2026-03-06';
BEGIN
    PERFORM meta.publish_promotions(cutoff);
    IF (SELECT array_agg(n) FROM sample JOIN erp.orders USING(order_id)
        JOIN crm.promo_participation USING(order_no)) IS DISTINCT FROM ARRAY[3]::bigint[]
        OR meta.publish_promotions(cutoff)<>0 THEN
        RAISE EXCEPTION 'Неверный порядок отмены и публикации CRM';
    END IF;
    RAISE NOTICE 'PASS: отмена до, в момент и после публикации CRM';
END $$;
ROLLBACK;

CREATE TEMP TABLE prev_orders AS TABLE erp.orders WITH NO DATA;
CREATE TEMP TABLE prev_clients AS TABLE erp.customers WITH NO DATA;
CREATE TEMP TABLE prev_payments AS TABLE erp.payments WITH NO DATA;
CREATE TEMP TABLE prev_returns AS TABLE erp.returns WITH NO DATA;
CREATE TEMP TABLE prev_stock AS TABLE erp.inventory WITH NO DATA;
CREATE TEMP TABLE prev_crm AS TABLE crm.promo_participation WITH NO DATA;

DO $$
DECLARE d date; actual jsonb; expected jsonb;
BEGIN
    FOR i IN 1..47 LOOP
        d := date '2026-03-01'+i;
        TRUNCATE prev_orders,prev_clients,prev_payments,prev_returns,prev_stock,prev_crm;
        INSERT INTO prev_orders TABLE erp.orders;
        INSERT INTO prev_clients TABLE erp.customers;
        INSERT INTO prev_payments TABLE erp.payments;
        INSERT INTO prev_returns TABLE erp.returns;
        INSERT INTO prev_stock TABLE erp.inventory;
        INSERT INTO prev_crm TABLE crm.promo_participation;
        actual := meta.simulate_day(d);
        SELECT jsonb_build_object(
            'paid', (SELECT count(DISTINCT order_id) FROM erp.payments WHERE paid_ts::date=d),
            'shipped', count(*) FILTER (WHERE o.shipped_at::date=d),
            'delivered', count(*) FILTER (WHERE o.delivered_at::date=d),
            'cancelled', count(*) FILTER (WHERE o.cancelled_at::date=d),
            'new_orders', count(*) FILTER (WHERE b.order_id IS NULL),
            'late_arriving', count(*) FILTER (WHERE b.order_id IS NULL AND o.order_ts::date<d),
            'amount_fixes', count(*) FILTER (WHERE b.total_amount<>o.total_amount),
            'returns_new', (SELECT count(*) FROM erp.returns WHERE return_ts::date=d),
            'crm_rows', (SELECT count(*) FROM crm.promo_participation WHERE sync_ts::date=d),
            'inventory_rows', (SELECT count(*) FROM erp.inventory WHERE snap_date=d),
            'city_moves', (SELECT count(*) FROM prev_clients p JOIN erp.customers c USING(customer_id) WHERE p.city<>c.city),
            'segment_changes', (SELECT count(*) FROM prev_clients p JOIN erp.customers c USING(customer_id) WHERE p.segment<>c.segment)
        ) INTO expected FROM erp.orders o LEFT JOIN prev_orders b USING(order_id);
        IF NOT actual @> expected OR actual IS DISTINCT FROM (SELECT stats FROM meta.simulated_days WHERE sim_date=d) THEN
            RAISE EXCEPTION 'День %: журнал %, по таблицам %',d,actual,expected;
        END IF;
        IF EXISTS (TABLE prev_stock EXCEPT TABLE erp.inventory)
           OR EXISTS (TABLE prev_crm EXCEPT TABLE crm.promo_participation)
           OR EXISTS (TABLE prev_returns EXCEPT TABLE erp.returns) THEN
            RAISE EXCEPTION 'День %: изменены ранее опубликованные события',d;
        END IF;
        IF EXISTS (
            SELECT FROM prev_payments b LEFT JOIN erp.payments p USING(payment_id)
            WHERE p.payment_id IS NULL OR (b.order_id,b.amount,b.method,b.paid_ts) <>
                (p.order_id,p.amount,p.method,p.paid_ts) OR p.refunded_amount < b.refunded_amount
                OR (p.refunded_amount>b.refunded_amount AND p.updated_at::date<>d)
        ) THEN RAISE EXCEPTION 'День %: нарушена история списаний и выплат',d; END IF;
        IF EXISTS (
            SELECT FROM prev_orders b LEFT JOIN erp.orders o USING(order_id)
            WHERE o.order_id IS NULL OR (b.customer_id,b.store_id,b.order_no,b.order_ts,b.channel) <>
                (o.customer_id,o.store_id,o.order_no,o.order_ts,o.channel)
                OR (b IS DISTINCT FROM o AND o.updated_at::date<>d)
        ) THEN RAISE EXCEPTION 'День %: изменены реквизиты заказа или пропущен updated_at',d; END IF;
    END LOOP;
    RAISE NOTICE 'PASS: 47 закрытий дня, 12 показателей журнала, заказы, платежи, возвраты, остатки и CRM';
END $$;

-- Чистый платёж может совпасть даже при завышении и списания, и выплаты.
-- Восстановим обе суммы отдельно из цен и условий на момент покупки.
CREATE TEMP VIEW accounting_amounts AS
WITH baskets AS (
    SELECT order_id, sum(qty * unit_price) AS gross,
           sum((qty / 3) * unit_price) AS bundle
    FROM erp.order_lines GROUP BY order_id
), initial AS (
    SELECT order_id, gross, greatest(0, gross - CASE mechanics
        WHEN 'fixed' THEN discount_value
        WHEN 'percent' THEN round(gross * discount_value / 100)
        WHEN 'bundle' THEN bundle ELSE 0 END) AS original
    FROM baskets LEFT JOIN meta.order_promotions USING(order_id)
), payments AS (
    SELECT order_id, sum(amount) AS charged, sum(refunded_amount) AS refunded
    FROM erp.payments GROUP BY order_id
), returned AS (
    SELECT order_id, sum(refund_amount) AS merchandise
    FROM erp.returns JOIN erp.order_lines USING(order_line_id) GROUP BY order_id
)
SELECT count(*) AS orders,
       count(*) FILTER (WHERE paid_at IS NOT NULL AND charged IS DISTINCT FROM original) AS wrong_charge,
       count(*) FILTER (WHERE total_amount <> greatest(0, original -
           round(gross * coalesce(a.discount_pct,0) / 100))) AS wrong_discount,
       count(*) FILTER (WHERE paid_at IS NOT NULL AND refunded IS DISTINCT FROM
           CASE WHEN o.status='cancelled' THEN original
                ELSE original - total_amount + coalesce(merchandise,0) END) AS wrong_refund
FROM erp.orders o JOIN initial USING(order_id)
LEFT JOIN payments USING(order_id) LEFT JOIN returned USING(order_id)
LEFT JOIN meta.order_adjustments a USING(order_id);

TABLE accounting_amounts;
DO $$
BEGIN
    IF EXISTS (SELECT FROM accounting_amounts WHERE orders=0 OR wrong_charge+wrong_discount+wrong_refund>0)
    THEN RAISE EXCEPTION 'Ошибка исходного списания, скидки или возмещения'; END IF;
    RAISE NOTICE 'PASS: исходное списание, стоимость после скидок и возмещение';
END $$;
