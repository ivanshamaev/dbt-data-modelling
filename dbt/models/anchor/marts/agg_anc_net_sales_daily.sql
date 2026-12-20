{{ config(
    materialized='view',
    schema='iceberg.anchor_marts',
    tags=['anchor', 'mart'],
) }}

-- Сначала приводим каждую меру к заказу. Иначе сплиты платежей и частичные
-- возвраты умножают друг друга при соединении.
with sales as (
    select
        order_id,
        sum(line_amount) as gross_amt
    from {{ ref('latest_anc_order_line') }}
    group by 1
),

refunds as (
    select
        l.order_id,
        sum(r.refund_amount) as refund_amt
    from {{ ref('latest_anc_return') }} r
    inner join {{ ref('tie_order_order_line') }} l on r.order_line_id = l.order_line_id
    group by 1
),

payments as (
    select
        order_id,
        sum(amount - refunded_amount) as net_payment_amt
    from {{ ref('latest_anc_payment') }}
    group by 1
)

select
    cast(o.order_ts as date) as sales_date,
    o.channel,
    sum(s.gross_amt) as gross_revenue_amt,
    sum(coalesce(r.refund_amt, 0)) as refund_amt,
    sum(s.gross_amt - coalesce(r.refund_amt, 0)) as net_revenue_amt,
    sum(p.net_payment_amt) as net_payment_amt
from {{ ref('latest_anc_order') }} o
inner join sales s on o.order_id = s.order_id
left join refunds r on o.order_id = r.order_id
left join payments p on o.order_id = p.order_id
where o.status in ('paid', 'shipped', 'delivered', 'returned')
group by 1, 2
