{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    customer_id,
    segment,
    city,
    region,
    registered_at,
    updated_at,
    deleted_at,
    deleted_at is not null                                      as is_deleted,
    {{ hash_key('customer_id') }}                               as customer_key,
    {{ hash_key(['customer_id', 'cast(updated_at as date)']) }} as customer_sk_v
from {{ source('erp_pg', 'customers') }}
