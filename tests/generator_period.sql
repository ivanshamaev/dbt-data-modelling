SET timezone = 'UTC';
SET datestyle = 'ISO, MDY';
\if :{?first_day}
\else
\set first_day '2026-06-01'
\endif
\if :{?months}
\else
\set months 6
\endif
CREATE TEMP TABLE audit_bounds AS
SELECT :'first_day'::date AS first_day,
       (:'first_day'::date + interval '1 month')::date AS first_live_day,
       (:'first_day'::date + make_interval(months => :'months'::int))::date - 1 AS last_day;

-- Сверка журналов по конечным таблицам. Даты событий не должны изменяться задним числом.
CREATE TEMP TABLE audit_daily AS
WITH events(event_day, metric) AS (
    SELECT paid_ts::date, 'paid' FROM erp.payments GROUP BY 1, order_id
    UNION ALL SELECT shipped_at::date, 'shipped' FROM erp.orders WHERE shipped_at IS NOT NULL
    UNION ALL SELECT delivered_at::date, 'delivered' FROM erp.orders WHERE delivered_at IS NOT NULL
    UNION ALL SELECT cancelled_at::date, 'cancelled' FROM erp.orders WHERE cancelled_at IS NOT NULL
    UNION ALL SELECT return_ts::date, 'returns_new' FROM erp.returns
    UNION ALL SELECT sync_ts::date, 'crm_rows' FROM crm.promo_participation
    UNION ALL SELECT snap_date, 'inventory_rows' FROM erp.inventory
), daily AS (
    SELECT event_day, metric, count(*) AS total FROM events GROUP BY 1,2
)
SELECT d.day::date AS day, k.metric, (s.stats->>k.metric)::bigint AS logged,
       coalesce(daily.total,0) AS actual
FROM audit_bounds b
CROSS JOIN LATERAL generate_series(b.first_live_day, b.last_day, interval '1 day') d(day)
CROSS JOIN unnest(ARRAY['paid','shipped','delivered','cancelled','returns_new','crm_rows','inventory_rows']) k(metric)
LEFT JOIN meta.simulated_days s ON s.sim_date=d.day::date
LEFT JOIN daily ON daily.event_day=d.day::date AND daily.metric=k.metric;

SELECT metric, count(*) AS days,
       count(*) FILTER (WHERE logged IS DISTINCT FROM actual) AS mismatches
FROM audit_daily GROUP BY metric ORDER BY metric;

DO $$
DECLARE bounds record;
BEGIN
    SELECT * INTO STRICT bounds FROM audit_bounds;
    IF EXISTS (SELECT FROM audit_daily WHERE logged IS DISTINCT FROM actual) THEN
        RAISE EXCEPTION 'Итоговые таблицы расходятся с журналом симуляции';
    END IF;
    IF (SELECT count(*) FROM meta.simulated_days) <> bounds.last_day - bounds.first_live_day + 2
       OR (SELECT min(order_ts)::date FROM erp.orders) IS DISTINCT FROM bounds.first_day
       OR (SELECT max(order_ts)::date FROM erp.orders) IS DISTINCT FROM bounds.last_day
       OR (SELECT count(DISTINCT order_ts::date) FROM erp.orders) <> bounds.last_day - bounds.first_day + 1 THEN
        RAISE EXCEPTION 'Нарушены границы или полнота проверяемого периода';
    END IF;
    RAISE NOTICE 'PASS: дней заказов %, закрытий операционного дня %, сверок журнала %',
        bounds.last_day-bounds.first_day+1, bounds.last_day-bounds.first_live_day+1,
        (SELECT count(*) FROM audit_daily);
END $$;

-- Участия считаем по месяцу покупки. Обе связи с CRM агрегируем на уровне заказа.
CREATE TEMP TABLE audit_monthly AS
SELECT date_trunc('month', o.order_ts)::date AS month_start,
       count(*) AS orders, count(o.paid_at) AS paid_orders,
       count(*) FILTER (WHERE o.status='cancelled') AS cancelled,
       count(p.order_id) AS promo_orders, count(c.order_no) AS published
FROM erp.orders o
LEFT JOIN meta.order_promotions p USING (order_id)
LEFT JOIN (SELECT DISTINCT order_no FROM crm.promo_participation) c USING (order_no)
GROUP BY 1;
SELECT * FROM audit_monthly ORDER BY month_start;

-- Для профиля аудита (100 заказов в день) целый месяц без акций указывает
-- на исчерпание расписания. Проверяем и будущий план, и реальную публикацию.
DO $$
BEGIN
    IF EXISTS (SELECT FROM audit_monthly CROSS JOIN audit_bounds
               WHERE month_start >= first_live_day AND (promo_orders=0 OR published=0))
       OR NOT EXISTS (SELECT FROM crm.promotions CROSS JOIN audit_bounds
                      WHERE status='planned' AND starts_at > last_day + 7) THEN
        RAISE EXCEPTION 'Пропущены месяцы работы CRM или исчерпан календарь акций';
    END IF;
    RAISE NOTICE 'PASS: промо и публикация CRM во все месяцы симуляции, календарь продлён';
END $$;

SELECT format('SELECT %L AS source_table, count(*) AS rows FROM %I.%I;',
              table_schema||'.'||table_name, table_schema, table_name)
FROM information_schema.tables WHERE table_schema IN ('erp','crm') AND table_type='BASE TABLE'
ORDER BY table_schema,table_name
\gexec
