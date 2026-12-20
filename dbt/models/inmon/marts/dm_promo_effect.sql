{{ config(
    materialized='view',
    schema='iceberg.inmon_marts',
    tags=['inmon', 'mart'],
) }}

{# CRM и ERP связаны в int_promo_participation. #}
{# L32 (fan-out, пойман R4 живым прогоном 2026-10-31): заказ в нескольких #}
{# промо (~2.25 в среднем) умножал выручку — участия дедуплируются до флага #}
{# «заказ промо» (та же механика, что tie_order_promo в anchor). CRM-орфаны не создают ERP-продаж. #}
select
    case when p.order_id is not null then 'promo' else 'organic' end as order_type,
    count(distinct l.order_id)                                      as orders_cnt,
    sum(l.line_amount)                                              as revenue_amt
from {{ ref('int_order_lines') }} l
inner join {{ ref('int_orders') }} o
    on l.order_id = o.order_id
inner join {{ ref('int_order_states') }} os
    on
        l.order_id = os.order_id
        and os.is_current
left join (
    select distinct order_id
    from {{ ref('int_promo_participation') }}
) p
    on o.order_id = p.order_id
where
    l.is_current
    and os.status in ('paid', 'shipped', 'delivered', 'returned')
group by 1
