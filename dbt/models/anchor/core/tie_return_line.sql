{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

select
    r.return_id,
    r.order_line_id,
    a.insert_time
from {{ ref('stg_anc_erp__returns') }} r
inner join {{ ref('anc_return') }} a on r.return_id = a.return_id
