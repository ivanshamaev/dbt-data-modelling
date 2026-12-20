{{ config(
    materialized='view',
    schema='iceberg.vault_core',
    tags=['vault', 'bv'],
) }}

{{ category_intervals(ref('s_product_erp'), 'product_hk', 'effective_from', 'load_ts') }}
