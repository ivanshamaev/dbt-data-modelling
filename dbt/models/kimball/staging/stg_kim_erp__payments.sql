{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    payment_id,
    order_id,
    paid_ts,
    method,
    amount,
    status,
    refunded_amount,
    refunded_at,
    updated_at
from {{ source('erp_pg', 'payments') }}
