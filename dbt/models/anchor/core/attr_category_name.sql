{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

select
    a.category_id,
    s.name as value,
    a.insert_time
from {{ ref('anc_category') }} a
inner join {{ ref('stg_anc_erp__categories') }} s on a.category_id = s.category_id
