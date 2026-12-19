SET timezone = 'UTC';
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
