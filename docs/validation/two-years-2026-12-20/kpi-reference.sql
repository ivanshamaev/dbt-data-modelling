-- PostgreSQL, UTC. Срезы до первой загрузки и после одного simulate_day.
-- Для заказов до конца базового дня используем сохранённые сегменты,
-- регионы и категории. Правило совпадает с контрактом истории проекта.
SET TIME ZONE 'UTC';
CREATE TEMP TABLE sales AS
SELECT o.order_id, o.order_no, o.order_ts::date AS day, o.customer_id, o.store_id, o.channel,
       o.total_amount, s.region AS store_region, c.registered_at,
       CASE WHEN o.order_ts::date <= b.baseline_day THEN b.segment ELSE c.segment END AS segment,
       CASE WHEN o.order_ts::date <= b.baseline_day THEN b.region ELSE c.region END AS customer_region
FROM erp.orders o
JOIN erp.stores s USING (store_id)
JOIN erp.customers c USING (customer_id)
LEFT JOIN meta.course_customer_baseline_20261031 b USING (customer_id)
WHERE o.status IN ('paid','shipped','delivered','returned');

CREATE TEMP TABLE lines AS
SELECT l.order_line_id, l.line_amount, s.day, p.sku, p.brand, p.launched_at,
       a.name AS category_l1, b.name AS category_l2, c.name AS category_l3
FROM sales s
JOIN erp.order_lines l USING (order_id)
JOIN erp.products p USING (product_id)
LEFT JOIN meta.baseline_products old USING (product_id)
JOIN erp.categories c ON c.category_id =
    CASE WHEN s.day <= (SELECT min(baseline_day) FROM meta.course_customer_baseline_20261031)
         THEN coalesce(old.category_id,p.category_id) ELSE p.category_id END
JOIN erp.categories b ON b.category_id=c.parent_category_id
JOIN erp.categories a ON a.category_id=b.parent_category_id;

CREATE TEMP TABLE daily AS
SELECT day, store_id, store_region, channel, count(*) AS n, sum(total_amount) AS amount
FROM sales GROUP BY 1,2,3,4;
SELECT '01', * FROM daily;
SELECT '02', sku, brand, category_l1, category_l2, category_l3, sum(line_amount)
FROM lines WHERE day >= DATE '2026-01-01' AND day < DATE '2026-04-01'
GROUP BY 2,3,4,5,6 ORDER BY 7 DESC LIMIT 10;
SELECT '03', channel, count(*), sum(total_amount), avg(total_amount)
FROM sales GROUP BY 2;
SELECT '04', count(*), count(paid_at), count(shipped_at), count(delivered_at), count(cancelled_at),
       avg(trunc(extract(epoch FROM paid_at-order_ts)))/60,
       avg(trunc(extract(epoch FROM shipped_at-paid_at)))/60,
       avg(trunc(extract(epoch FROM delivered_at-shipped_at)))/60
FROM erp.orders;
WITH amounts AS (
    SELECT category_l1, category_l3, sum(line_amount) AS amount FROM lines GROUP BY 1,2
)
SELECT '05', category_l1, category_l3, r.reason, count(*), sum(r.qty), sum(r.refund_amount),
       a.amount, sum(r.refund_amount)::numeric/nullif(a.amount,0)
FROM erp.returns r JOIN lines USING(order_line_id) JOIN amounts a USING(category_l1,category_l3)
GROUP BY 2,3,4,8;
SELECT '06', method, status, count(*), sum(amount), sum(refunded_amount), sum(amount-refunded_amount)
FROM erp.payments GROUP BY 2,3;
SELECT '07', segment, count(*), sum(total_amount), sum(total_amount)::numeric/count(DISTINCT customer_id)
FROM sales GROUP BY 2;
WITH cohort AS (
    SELECT DISTINCT customer_id, to_char(registered_at,'YYYY-MM') AS registered_month,
      (extract(year FROM day)-extract(year FROM registered_at))*12
      + extract(month FROM day)-extract(month FROM registered_at) AS age_months
    FROM sales
)
SELECT '08', registered_month, count(DISTINCT customer_id) FILTER (WHERE age_months<0),
       count(*) FILTER (WHERE age_months=0), count(*) FILTER (WHERE age_months=1),
       count(*) FILTER (WHERE age_months=2), count(*) FILTER (WHERE age_months=3),
       count(DISTINCT customer_id) FILTER (WHERE age_months>=6)
FROM cohort GROUP BY 2;
SELECT '09', store_id, product_id, count(*) FROM erp.inventory WHERE qty_on_hand=0
GROUP BY 2,3 ORDER BY 4 DESC,2,3 LIMIT 100;
SELECT '10', CASE WHEN day<launched_at THEN 'before_launch'
                  WHEN day-launched_at<=90 THEN 'new' ELSE 'old' END,
       sum(line_amount), sum(line_amount)::numeric/(SELECT sum(total_amount) FROM sales)
FROM lines GROUP BY 2;
SELECT '11', store_region, customer_region, sum(total_amount) FROM sales GROUP BY 2,3;
SELECT '12', d.day,d.store_id,d.store_region,d.channel,d.amount,w.amount,
       d.amount-w.amount,(d.amount-w.amount)::numeric/nullif(w.amount,0)
FROM daily d LEFT JOIN daily w ON w.day=d.day-7 AND w.store_id=d.store_id AND w.channel=d.channel
WHERE d.day=(SELECT max(day) FROM daily);
WITH promo AS (
    SELECT DISTINCT ON (p.order_no) p.order_no,c.mechanics
    FROM crm.promo_participation p JOIN crm.promotions c USING(promo_id)
    ORDER BY p.order_no, md5(p.promo_id)
)
SELECT '13', coalesce(p.mechanics,'none'), CASE WHEN p.order_no IS NULL THEN 'organic' ELSE 'promo' END,
       count(*),sum(total_amount),avg(total_amount)
FROM sales s LEFT JOIN promo p USING(order_no) GROUP BY 2,3;
SELECT 'pit', segment, sum(total_amount), count(*) FROM sales
WHERE day >= (SELECT max(order_ts)::date-179 FROM erp.orders) GROUP BY 2;
