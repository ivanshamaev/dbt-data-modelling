select coalesce(r.return_id, s.return_id) as return_id
from {{ ref('latest_anc_return') }} r
full outer join {{ ref('stg_anc_erp__returns') }} s on r.return_id = s.return_id
where r.return_id is null or s.return_id is null
    or not (r.order_line_id <=> s.order_line_id)
    or not (r.return_ts <=> s.return_ts)
    or not (r.qty <=> s.qty)
    or not (r.reason <=> s.reason)
    or not (r.refund_amount <=> s.refund_amount)
