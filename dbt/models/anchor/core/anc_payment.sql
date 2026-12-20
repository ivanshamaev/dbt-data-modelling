{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

select
    payment_id,
    min(_loaded_at) as insert_time
from {{ ref('obs_anc_erp__payments') }}
group by 1
