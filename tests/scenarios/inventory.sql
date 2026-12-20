SELECT 'anchor' AS contour, snap_date, category_id
FROM iceberg.PREFIXanchor_marts.agg_anc_inventory_daily WHERE product_id=2
UNION ALL
SELECT 'inmon', snap_date, category_id
FROM iceberg.PREFIXinmon_marts.dm_inventory_daily WHERE product_id=2
UNION ALL
SELECT 'kimball', snap_date, category_id
FROM PREFIXanalytics.fact_inventory_daily WHERE product_id=2
UNION ALL
SELECT 'vault', snap_date, category_id
FROM iceberg.PREFIXvault_marts.im_inventory_daily WHERE product_id=2
ORDER BY 1,2;
