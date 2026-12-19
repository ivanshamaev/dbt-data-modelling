SET timezone = 'UTC';
SELECT n.nspname AS schema_name, c.relname AS table_name, pg_get_constraintdef(k.oid) AS relation
FROM pg_constraint k JOIN pg_class c ON c.oid=k.conrelid
JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname IN ('erp','crm') AND k.contype IN ('p','f','u')
ORDER BY 1,2,3;

SELECT table_schema, table_name, (xpath('/row/n/text()',query_to_xml(
    format('SELECT count(*) AS n FROM %I.%I',table_schema,table_name),false,true,'')))[1] AS rows
FROM information_schema.tables WHERE table_schema IN ('erp','crm') ORDER BY 1,2;

-- Два окна по 28 дней и последние 26 дней истории с переходом через T0.
CREATE TEMP TABLE return_cohorts AS
WITH cohorts AS (
    SELECT CASE WHEN delivered_at::date <= t0-26 THEN 'seed'
                WHEN delivered_at::date <= t0 THEN 'boundary' ELSE 'live' END AS phase,
           order_id, delivered_at
    FROM erp.orders CROSS JOIN (SELECT v::date AS t0 FROM meta.config WHERE k='t0') cfg
    WHERE delivered_at::date BETWEEN t0-53 AND t0
       OR delivered_at::date BETWEEN t0+8 AND t0+35
), lines AS (
    SELECT phase, l.order_line_id, l.qty, coalesce(sum(r.qty),0) AS returned
    FROM cohorts c JOIN erp.order_lines l USING (order_id)
    LEFT JOIN erp.returns r ON r.order_line_id=l.order_line_id
        AND r.return_ts BETWEEN c.delivered_at AND c.delivered_at + interval '26 days'
    GROUP BY phase, l.order_line_id, l.qty
)
SELECT phase, count(*) AS lines, count(*) FILTER (WHERE returned>0) AS affected,
       round(100*avg((returned>0)::int),2) AS lines_pct,
       round(100*sum(returned)/sum(qty),2) AS units_pct
FROM lines GROUP BY phase;
SELECT * FROM return_cohorts ORDER BY phase DESC;

-- Допуск для аналитического прогона с несколькими тысячами строк на окно.
DO $$
BEGIN
    IF (SELECT count(*) FROM return_cohorts) <> 3 OR EXISTS (
        SELECT FROM return_cohorts WHERE lines < 5000 OR lines_pct NOT BETWEEN 3 AND 5
    ) THEN
        RAISE EXCEPTION 'Ожидалось 3 окна от 5000 позиций с долей возвратов 3–5%%';
    END IF;
    IF NOT EXISTS (
        SELECT FROM erp.returns r JOIN erp.order_lines l USING (order_line_id)
        JOIN erp.orders o USING (order_id)
        CROSS JOIN (SELECT v::date AS t0 FROM meta.config WHERE k='t0') cfg
        WHERE o.delivered_at::date <= t0 AND r.return_ts::date > t0
    ) THEN
        RAISE EXCEPTION 'Нет перенесённых возвратов из истории';
    END IF;
    RAISE NOTICE 'PASS: доля возвратов в трёх окнах и перенос через T0';
END $$;

SELECT channel, count(*) AS orders, round(avg(total_amount)) AS avg_rub,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY total_amount) AS median_rub,
       count(*) FILTER (WHERE status='cancelled') AS cancelled,
       count(*) FILTER (WHERE paid_at IS NOT NULL) AS paid,
       count(*) FILTER (WHERE paid_at::date>order_ts::date) AS paid_later,
       count(*) FILTER (WHERE delivered_at IS NOT NULL) AS delivered
FROM erp.orders GROUP BY channel ORDER BY channel;

SELECT count(*) AS paid_orders, count(*) FILTER (WHERE n=2) AS split,
       round(100*avg((n=2)::int),2) AS split_pct
FROM (SELECT order_id,count(*) AS n FROM erp.payments GROUP BY order_id) p;

SELECT count(*) AS participations, count(*) FILTER (WHERE o.order_id IS NULL) AS unmatched,
       min(sync_ts-attached_at) AS min_lag, max(sync_ts-attached_at) AS max_lag
FROM crm.promo_participation LEFT JOIN erp.orders o USING (order_no);

-- Признак split не должен автоматически означать участие в акции.
SELECT count(*) AS gift_payments, count(pr.order_id) AS with_promo,
       count(*) FILTER (WHERE pr.order_id IS NULL) AS without_promo,
       count(*) FILTER (WHERE p.amount=0) AS zero_gifts
FROM erp.payments p LEFT JOIN meta.order_promotions pr USING(order_id)
WHERE p.method='gift';
DO $$
BEGIN
    IF (SELECT count(DISTINCT (pr.order_id IS NULL))
        FROM erp.payments p LEFT JOIN meta.order_promotions pr USING(order_id)
        WHERE p.method='gift') <> 2 THEN
        RAISE EXCEPTION 'Нужны split-платежи с акцией и без неё';
    END IF;
END $$;
