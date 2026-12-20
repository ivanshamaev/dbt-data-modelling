{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    store_id,
    name,
    format,
    city,
    region,
    opened_at,
    closed_at,
    closed_at is not null      as is_closed,
    {{ hash_key('store_id') }} as store_key
from {{ source('erp_pg', 'stores') }}
