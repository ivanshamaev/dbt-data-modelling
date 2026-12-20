{{ config(
    materialized='table',
    schema='iceberg.inmon_core',
) }}

select
    promo_id,
    promo_key
from {{ ref('stg_in_crm__promotions') }}
