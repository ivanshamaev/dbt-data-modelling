{{ config(
    materialized='incremental',
    schema='iceberg.vault_core',
    incremental_strategy='default',
    tags=['vault'],
) }}

with src as (
    select
        category_id,
        {{ hash_key('category_id') }} as category_hk
    from {{ ref('stg_dv_erp__categories') }}
)

select
    src.category_hk,
    src.category_id,
    cast(now() as date) as load_date,
    'erp'               as record_source
from src
{% if is_incremental() %}
    where not exists (
        select 1 from {{ this }} t
        where t.category_hk = src.category_hk
    )
{% endif %}
