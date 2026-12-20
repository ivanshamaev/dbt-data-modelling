-- Независимая сверка по платежам, включая сплиты и денежные корректировки.
with payments as (
    select
        cast(o.order_ts as date) as sales_date,
        o.channel,
        sum(p.amount - p.refunded_amount) as net_amt
    from {{ ref('int_payments') }} p
    inner join {{ ref('int_orders') }} o on p.order_id = o.order_id
    inner join {{ ref('int_order_states') }} s on p.order_id = s.order_id
    where p.is_current and s.is_current and s.status in ('paid', 'shipped', 'delivered', 'returned')
    group by 1, 2
)

select coalesce(n.sales_date, p.sales_date, g.sales_date) as sales_date,
       coalesce(n.channel, p.channel, g.channel) as channel
from {{ ref('dm_net_sales_daily') }} n
full outer join payments p on n.sales_date = p.sales_date and n.channel = p.channel
full outer join {{ ref('dm_sales_daily') }} g on n.sales_date = g.sales_date and n.channel = g.channel
where not (n.net_revenue_amt <=> p.net_amt) or not (n.gross_revenue_amt <=> g.revenue_amt)
