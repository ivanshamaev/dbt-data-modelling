{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

select
    a.store_id,
    s.name as value,
    a.insert_time
from {{ ref('anc_store') }} a
inner join {{ ref('stg_anc_erp__stores') }} s on a.store_id = s.store_id
