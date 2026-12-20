{{ config(
    materialized='view',
    schema='iceberg.inmon_marts',
    tags=['inmon', 'mart'],
) }}

select
    cast(r.return_ts as date) as return_date,
    o.channel,
    count(*) as returns_cnt,
    sum(r.qty) as returned_qty,
    sum(r.refund_amount) as refund_amt
from {{ ref('int_returns') }} r
inner join {{ ref('int_order_lines') }} l
    on r.order_line_id = l.order_line_id and l.is_current
inner join {{ ref('int_orders') }} o
    on l.order_id = o.order_id
group by 1, 2
