{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    promo_id,
    name,
    mechanics,
    discount_value,
    starts_at,
    ends_at,
    status,
    updated_at,
    {{ hash_key('promo_id') }} as promo_key
from {{ source('crm_pg', 'promotions') }}
