{{ config(
    materialized='incremental',
    schema='iceberg.vault_core',
    incremental_strategy='default',
    tags=['vault'],
) }}

-- ERP не передаёт время переименования категории. Храним время наблюдения.
with src as (
    select
        category_key as category_hk,
        {{ hash_diff(['name', 'parent_category_id']) }} as hash_diff,
        name,
        parent_category_id
    from {{ ref('stg_dv_erp__categories') }}
)

select
    src.category_hk,
    src.hash_diff,
    src.name,
    src.parent_category_id,
    now() as load_ts,
    'erp' as record_source
from src
{% if is_incremental() %}
    left join (
        select
            category_hk,
            hash_diff,
            row_number() over (
                partition by category_hk
                order by load_ts desc
            ) as rn
        from {{ this }}
    ) prev on src.category_hk = prev.category_hk and prev.rn = 1
    where prev.category_hk is null or src.hash_diff <> prev.hash_diff
{% endif %}
