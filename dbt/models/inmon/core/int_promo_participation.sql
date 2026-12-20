{{ config(
    materialized='table',
    schema='iceberg.inmon_core',
) }}

-- Сохраняем участия без заказа ERP. При поздней загрузке заказа связь восстановится.
select
    p.participation_id,
    p.promo_id,
    p.order_no,
    o.order_id,
    p.attached_at,
    p.sync_ts
from {{ ref('stg_in_crm__promo_participation') }} p
left join {{ ref('int_orders') }} o
    on p.order_no = o.order_no
