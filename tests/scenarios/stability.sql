SELECT 'obs_anc_crm__promotions' AS model,cast(promo_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXanchor_stage.obs_anc_crm__promotions
UNION ALL
SELECT 'obs_anc_erp__customers' AS model,cast(customer_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXanchor_stage.obs_anc_erp__customers
UNION ALL
SELECT 'obs_anc_erp__order_lines' AS model,cast(order_line_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXanchor_stage.obs_anc_erp__order_lines
UNION ALL
SELECT 'obs_anc_erp__orders' AS model,cast(order_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXanchor_stage.obs_anc_erp__orders
UNION ALL
SELECT 'obs_anc_erp__payments' AS model,cast(payment_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXanchor_stage.obs_anc_erp__payments
UNION ALL
SELECT 'obs_anc_erp__products' AS model,cast(product_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXanchor_stage.obs_anc_erp__products
UNION ALL
SELECT 'obs_dv_crm__promotions' AS model,cast(promo_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXvault_stage.obs_dv_crm__promotions
UNION ALL
SELECT 'obs_dv_erp__customers' AS model,cast(customer_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXvault_stage.obs_dv_erp__customers
UNION ALL
SELECT 'obs_dv_erp__orders' AS model,cast(order_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXvault_stage.obs_dv_erp__orders
UNION ALL
SELECT 'obs_dv_erp__products' AS model,cast(product_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXvault_stage.obs_dv_erp__products
UNION ALL
SELECT 'obs_in_crm__promotions' AS model,cast(promo_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXinmon_stage.obs_in_crm__promotions
UNION ALL
SELECT 'obs_in_erp__customers' AS model,cast(customer_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXinmon_stage.obs_in_erp__customers
UNION ALL
SELECT 'obs_in_erp__order_lines' AS model,cast(order_line_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXinmon_stage.obs_in_erp__order_lines
UNION ALL
SELECT 'obs_in_erp__orders' AS model,cast(order_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXinmon_stage.obs_in_erp__orders
UNION ALL
SELECT 'obs_in_erp__payments' AS model,cast(payment_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXinmon_stage.obs_in_erp__payments
UNION ALL
SELECT 'obs_in_erp__products' AS model,cast(product_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXinmon_stage.obs_in_erp__products
UNION ALL
SELECT 'obs_kim_crm__promotions' AS model,cast(promo_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXkimball_stage.obs_kim_crm__promotions
UNION ALL
SELECT 'obs_kim_erp__customers' AS model,cast(customer_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXkimball_stage.obs_kim_erp__customers
UNION ALL
SELECT 'obs_kim_erp__products' AS model,cast(product_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXkimball_stage.obs_kim_erp__products
UNION ALL
SELECT 'brz_crm__promotions' AS model,cast(promo_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXmed_bronze.brz_crm__promotions
UNION ALL
SELECT 'brz_erp__customers' AS model,cast(customer_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXmed_bronze.brz_erp__customers
UNION ALL
SELECT 'brz_erp__order_lines' AS model,cast(order_line_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXmed_bronze.brz_erp__order_lines
UNION ALL
SELECT 'brz_erp__orders' AS model,cast(order_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXmed_bronze.brz_erp__orders
UNION ALL
SELECT 'brz_erp__payments' AS model,cast(payment_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXmed_bronze.brz_erp__payments
UNION ALL
SELECT 'brz_erp__products' AS model,cast(product_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXmed_bronze.brz_erp__products
UNION ALL
SELECT 'brz_erp__stores' AS model,cast(store_id AS varchar) AS entity_id,cast(updated_at AS varchar) AS valid_time,'' AS value,cast(_loaded_at AS varchar) AS insert_time,'' AS superseded_time FROM iceberg.PREFIXmed_bronze.brz_erp__stores
UNION ALL
SELECT 'attr_customer_city',cast(customer_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_customer_city
UNION ALL
SELECT 'attr_customer_segment',cast(customer_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_customer_segment
UNION ALL
SELECT 'attr_order_amount',cast(order_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_amount
UNION ALL
SELECT 'attr_order_channel',cast(order_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_channel
UNION ALL
SELECT 'attr_order_delivered_at',cast(order_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_delivered_at
UNION ALL
SELECT 'attr_order_line_amount',cast(order_line_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_line_amount
UNION ALL
SELECT 'attr_order_order_ts',cast(order_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_order_ts
UNION ALL
SELECT 'attr_order_paid_at',cast(order_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_paid_at
UNION ALL
SELECT 'attr_order_shipped_at',cast(order_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_shipped_at
UNION ALL
SELECT 'attr_order_status',cast(order_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_order_status
UNION ALL
SELECT 'attr_promo_mechanics',cast(promo_id AS varchar),cast(valid_from AS varchar),cast(value AS varchar),cast(insert_time AS varchar),coalesce(cast(superseded_time AS varchar),'') FROM iceberg.PREFIXanchor_core.attr_promo_mechanics
UNION ALL
SELECT 's_category_erp', category_hk, '', hash_diff, cast(load_ts AS varchar), '' FROM iceberg.PREFIXvault_core.s_category_erp
UNION ALL
SELECT 'anc_return', cast(return_id AS varchar), '', '', cast(insert_time AS varchar), '' FROM iceberg.PREFIXanchor_core.anc_return
ORDER BY 1,2,3,4,5,6;
