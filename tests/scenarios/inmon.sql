-- Итог фаз 00–06. Каждый COUNT проверяет также отсутствие дубликатов.
SELECT 'partial_returns' AS check_name, count(*) AS actual
FROM iceberg.PREFIXinmon_marts.dm_returns_daily
WHERE return_date='2026-10-31' AND channel='shop'
  AND returns_cnt=2 AND returned_qty=2 AND refund_amt=20000
UNION ALL
SELECT 'original_sale', count(*) FROM iceberg.PREFIXinmon_marts.dm_net_sales_daily
WHERE sales_date='2026-10-10' AND channel='shop'
  AND gross_revenue_amt=30000 AND refund_amt=20000 AND net_revenue_amt=10000
UNION ALL
SELECT 'cancelled_sale', count(*) FROM iceberg.PREFIXinmon_marts.dm_net_sales_daily
WHERE sales_date='2026-10-31' AND channel='web'
UNION ALL
SELECT 'inventory_categories', count(*) FROM iceberg.PREFIXinmon_marts.dm_inventory_daily
WHERE product_id=2 AND store_id=1 AND qty_available=7
  AND ((snap_date='2026-10-10' AND category_id=3) OR (snap_date='2026-10-31' AND category_id=4))
UNION ALL
SELECT 'promo_versions', count(*) FROM iceberg.PREFIXinmon_core.int_promotion_versions
WHERE promo_id='PR-1' AND (
    (valid_from='2026-10-31 08:00:00' AND valid_to='2026-10-31 22:00:00' AND ends_at='2026-11-30')
    OR (valid_from='2026-10-31 22:00:00' AND valid_to='2026-10-31 23:00:00' AND ends_at='2026-12-15')
    OR (valid_from='2026-10-31 23:00:00' AND is_current AND mechanics='fixed'))
ORDER BY 1;
