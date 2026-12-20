select coalesce(p.payment_id, s.payment_id) as payment_id
from {{ ref('latest_anc_payment') }} p
full outer join {{ ref('stg_anc_erp__payments') }} s on p.payment_id = s.payment_id
where p.payment_id is null or s.payment_id is null
    or not (p.order_id <=> s.order_id)
    or not (p.paid_ts <=> s.paid_ts)
    or not (p.amount <=> s.amount)
    or not (p.refunded_amount <=> s.refunded_amount)
    or not (p.refunded_at <=> s.refunded_at)
    or not (p.method <=> s.method)
    or not (p.status <=> s.status)
