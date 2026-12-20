{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

{{ category_intervals(ref('obs_anc_erp__products'), 'product_id', 'updated_at', '_loaded_at') }}
