-- Ожидания после двух частичных возвратов и отмены единственного заказа дня в web.
SELECT 'cancelled_sale' AS check_name, count(*) AS actual
FROM iceberg.PREFIXanchor_marts.agg_anc_net_sales_daily WHERE sales_date='2026-10-31' AND channel='web'
UNION ALL
SELECT 'original_sale', count(*) FROM iceberg.PREFIXanchor_marts.agg_anc_net_sales_daily
WHERE sales_date='2026-10-10' AND channel='shop' AND gross_revenue_amt=30000
  AND refund_amt=20000 AND net_revenue_amt=10000 AND net_payment_amt=10000
UNION ALL
SELECT 'partial_returns', count(*) FROM iceberg.PREFIXanchor_marts.agg_anc_returns_daily
WHERE return_date='2026-10-31' AND channel='shop' AND returns_cnt=2 AND returned_qty=2 AND refund_amt=20000
UNION ALL
SELECT 'payment_history', count(*) FROM iceberg.PREFIXanchor_core.attr_payment_amount
WHERE payment_id=301 AND value=28000 AND valid_from='2026-10-31 09:00:00'
ORDER BY 1;
