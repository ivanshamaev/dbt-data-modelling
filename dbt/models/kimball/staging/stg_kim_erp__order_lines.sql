{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    order_line_id,
    order_id,
    product_id,
    qty,
    unit_price,
    discount_pct,
    line_amount,
    updated_at,
    {{ hash_key('order_line_id') }} as order_line_key
from {{ source('erp_pg', 'order_lines') }}
