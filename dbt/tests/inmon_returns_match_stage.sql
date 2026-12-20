with events as (
    select cast(return_ts as date) as return_date, count(*) as events_cnt,
           sum(qty) as qty, sum(refund_amount) as amt
    from {{ ref('stg_in_erp__returns') }}
    group by 1
),

daily as (
    select return_date, sum(returns_cnt) as events_cnt,
           sum(returned_qty) as qty, sum(refund_amt) as amt
    from {{ ref('dm_returns_daily') }}
    group by 1
)

select coalesce(e.return_date, d.return_date) as return_date
from events e
full outer join daily d on e.return_date = d.return_date
where not (e.events_cnt <=> d.events_cnt) or not (e.qty <=> d.qty) or not (e.amt <=> d.amt)
