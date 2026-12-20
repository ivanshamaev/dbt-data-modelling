{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    order_id,
    order_no,
    customer_id,
    store_id,
    channel,
    status,
    order_ts,
    paid_at,
    shipped_at,
    delivered_at,
    cancelled_at,
    total_amount,
    updated_at,
    {{ hash_key('order_id') }} as order_key
from {{ source('erp_pg', 'orders') }}
