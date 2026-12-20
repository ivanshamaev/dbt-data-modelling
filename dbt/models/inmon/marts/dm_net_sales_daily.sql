{{ config(
    materialized='view',
    schema='iceberg.inmon_marts',
    tags=['inmon', 'mart'],
) }}

-- Возвраты относятся к дате продажи. Агрегация до соединения сохраняет
-- стоимость строки заказа при нескольких частичных возвратах.
with refunds as (
    select
        order_line_id,
        sum(refund_amount) as refund_amt
    from {{ ref('int_returns') }}
    group by 1
)

select
    cast(o.order_ts as date) as sales_date,
    o.channel,
    sum(l.line_amount) as gross_revenue_amt,
    sum(coalesce(r.refund_amt, 0)) as refund_amt,
    sum(l.line_amount) - sum(coalesce(r.refund_amt, 0)) as net_revenue_amt
from {{ ref('int_order_lines') }} l
inner join {{ ref('int_orders') }} o
    on l.order_id = o.order_id
inner join {{ ref('int_order_states') }} os
    on l.order_id = os.order_id and os.is_current
left join refunds r
    on l.order_line_id = r.order_line_id
where
    l.is_current
    and os.status in ('paid', 'shipped', 'delivered', 'returned')
group by 1, 2
