{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

select
    c.category_id,
    c.parent_category_id,
    a.insert_time
from {{ ref('stg_anc_erp__categories') }} c
inner join {{ ref('anc_category') }} a on c.category_id = a.category_id
where c.parent_category_id is not null
