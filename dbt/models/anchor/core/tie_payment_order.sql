{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

-- Платежи одного заказа сохраняют разные payment_id.
with ranked as (
    select
        payment_id,
        order_id,
        min(_loaded_at) over (partition by payment_id, order_id) as insert_time,
        row_number() over (
            partition by payment_id
            order by updated_at desc, _loaded_at desc
        ) as rn
    from {{ ref('obs_anc_erp__payments') }}
)

select
    payment_id,
    order_id,
    insert_time
from ranked
where rn = 1
