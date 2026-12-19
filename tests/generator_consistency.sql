-- Сверяем независимые представления событий после seed и после симуляции.
SET timezone = 'UTC';
CREATE TEMP TABLE consistency_checks AS
WITH bounds AS (
    SELECT max(sim_date) AS last_day,
           (SELECT v::date FROM meta.config WHERE k='t0')
           - (SELECT v::int FROM meta.config WHERE k='history_days') + 1 AS first_day
    FROM meta.simulated_days
), events AS (
    SELECT o.store_id, l.product_id, o.shipped_at::date AS snap_date,
           l.qty AS shipped, 0 AS returned, 0 AS reserved
    FROM erp.orders o JOIN erp.order_lines l USING (order_id)
    WHERE o.shipped_at IS NOT NULL
    UNION ALL
    SELECT o.store_id, l.product_id, r.return_ts::date, 0, r.qty, 0
    FROM erp.returns r JOIN erp.order_lines l USING (order_line_id) JOIN erp.orders o USING (order_id)
    UNION ALL
    -- На конец дня резерв есть от оплаты до дня отгрузки или отмены.
    SELECT o.store_id, l.product_id, o.paid_at::date + d.i, 0, 0, l.qty
    FROM erp.orders o JOIN erp.order_lines l USING (order_id) CROSS JOIN bounds
    CROSS JOIN LATERAL generate_series(0,
        coalesce(o.shipped_at::date,o.cancelled_at::date,last_day+1) - o.paid_at::date - 1) d(i)
), daily AS (
    SELECT store_id, product_id, snap_date, sum(shipped) AS shipped,
           sum(returned) AS returned, sum(reserved) AS reserved
    FROM events GROUP BY 1,2,3
), coverage AS (
    SELECT a.store_id, a.product_id, greatest(first_day, s.opened_at, p.launched_at) AS start_day,
           least(last_day, s.closed_at) AS end_day
    FROM meta.assortment a JOIN erp.stores s USING (store_id)
    JOIN erp.products p USING (product_id) CROSS JOIN bounds WHERE p.is_active
), snapshots AS (
    SELECT store_id, product_id, min(snap_date) AS lo, max(snap_date) AS hi, count(*) AS n
    FROM erp.inventory GROUP BY 1,2
), pay AS (
    SELECT order_id, count(*) AS n, min(amount) AS smallest,
           count(*) FILTER (WHERE method='gift') AS gifts
    FROM erp.payments GROUP BY order_id
), due AS (
    SELECT o.order_no, p.promo_id, p.attached_at, p.sync_due
    FROM meta.order_promotions p JOIN erp.orders o USING (order_id) CROSS JOIN bounds
    WHERE p.sync_due::date <= last_day
      AND (o.cancelled_at IS NULL OR p.sync_due < o.cancelled_at)
), published AS (
    SELECT * FROM crm.promo_participation WHERE order_no NOT LIKE 'ORD-X%'
)
SELECT 'stock_events' AS rule, count(*) AS violations
FROM meta.inventory_movements m FULL JOIN daily d USING (store_id, product_id, snap_date)
WHERE m.shipped_qty IS DISTINCT FROM coalesce(d.shipped,0)
   OR m.returned_qty IS DISTINCT FROM coalesce(d.returned,0)
   OR m.reserved_qty IS DISTINCT FROM coalesce(d.reserved,0)
UNION ALL
SELECT 'stock_coverage', count(*) FROM coverage c FULL JOIN snapshots i USING (store_id,product_id)
WHERE c.store_id IS NULL OR coalesce(n,0) <> greatest(0,end_day-start_day+1)
   OR lo < start_day OR hi > end_day
UNION ALL
SELECT 'closing_balance', count(*) FROM meta.inventory_balance b FULL JOIN (
    SELECT m.* FROM meta.inventory_movements m CROSS JOIN bounds WHERE snap_date=last_day
) m USING (store_id, product_id)
WHERE b.qty_on_hand IS DISTINCT FROM m.closing_qty OR b.qty_reserved IS DISTINCT FROM m.reserved_qty
UNION ALL
SELECT 'status_and_dates', count(*) FROM erp.orders
WHERE status <> CASE WHEN cancelled_at IS NOT NULL THEN 'cancelled'
                     WHEN delivered_at IS NOT NULL THEN CASE WHEN status='returned' THEN 'returned' ELSE 'delivered' END
                     WHEN shipped_at IS NOT NULL THEN 'shipped'
                     WHEN paid_at IS NOT NULL THEN 'paid' ELSE 'created' END
   OR (cancelled_at IS NOT NULL AND (shipped_at IS NOT NULL OR cancelled_at < paid_at))
UNION ALL
SELECT 'split_amounts', count(*) FROM pay
WHERE n NOT IN (1,2) OR gifts <> n-1 OR (n=2 AND smallest<=0)
UNION ALL
SELECT 'payment_channel', count(*) FROM erp.payments p JOIN erp.orders o USING (order_id)
WHERE p.updated_at < p.paid_ts OR (p.method <> 'gift' AND (o.channel='shop') = (p.method='online'))
UNION ALL
SELECT 'promotion_delivery', count(*) FROM due d FULL JOIN published c USING (order_no,promo_id)
WHERE d.attached_at IS DISTINCT FROM c.attached_at OR d.sync_due IS DISTINCT FROM c.sync_ts
UNION ALL
SELECT 'line_watermarks', count(*) FROM erp.order_lines l JOIN erp.orders o USING (order_id) CROSS JOIN bounds
WHERE l.updated_at < o.order_ts OR l.updated_at::date > last_day;

TABLE consistency_checks;
DO $$
DECLARE failures jsonb;
BEGIN
    SELECT jsonb_object_agg(rule,violations) INTO failures FROM consistency_checks WHERE violations<>0;
    IF failures IS NOT NULL THEN RAISE EXCEPTION 'Расхождения таблиц: %', failures; END IF;
    RAISE NOTICE 'PASS: 8 межтабличных сверок';
END $$;
