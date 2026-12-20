{{ config(
    materialized='view',
    schema='iceberg.anchor_marts',
    tags=['anchor', 'mart'],
) }}

select
    cast(r.return_ts as date) as return_date,
    o.channel,
    count(*) as returns_cnt,
    sum(r.qty) as returned_qty,
    sum(r.refund_amount) as refund_amt
from {{ ref('latest_anc_return') }} r
inner join {{ ref('tie_order_order_line') }} l on r.order_line_id = l.order_line_id
inner join {{ ref('latest_anc_order') }} o on l.order_id = o.order_id
group by 1, 2
