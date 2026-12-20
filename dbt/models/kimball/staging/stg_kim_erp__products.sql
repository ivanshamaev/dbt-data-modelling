{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    product_id,
    sku,
    category_id,
    brand,
    list_price,
    is_active,
    launched_at,
    updated_at,
    {{ hash_key('product_id') }} as product_key
from {{ source('erp_pg', 'products') }}
