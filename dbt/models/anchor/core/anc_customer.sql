{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

-- L5.4 · anc_customer: anchor — существование сущности (только ключ + insert_time).
select
    customer_id,
    min(_loaded_at) as insert_time
from {{ ref('obs_anc_erp__customers') }}
group by 1;
