{{ config(
    materialized='table',
    schema='iceberg.inmon_core',
) }}

-- Период действия акции и время изменения её условий в CRM независимы.
with ranked as (
    select
        promo_id,
        name,
        mechanics,
        discount_value,
        starts_at,
        ends_at,
        status,
        updated_at,
        row_number() over (
            partition by promo_id, updated_at
            order by _loaded_at desc
        ) as rn
    from {{ ref('obs_in_crm__promotions') }}
),

versions as (
    select
        promo_id,
        name,
        mechanics,
        discount_value,
        starts_at,
        ends_at,
        status,
        updated_at as valid_from,
        lead(updated_at) over (
            partition by promo_id
            order by updated_at
        ) as valid_to
    from ranked
    where rn = 1
)

select
    promo_id,
    name,
    mechanics,
    discount_value,
    starts_at,
    ends_at,
    status,
    valid_from,
    valid_to,
    valid_to is null as is_current
from versions
