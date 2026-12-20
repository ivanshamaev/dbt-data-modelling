-- При перезагрузке старых дней каждая исходная позиция должна сохраниться.
select coalesce(i.snap_date, s.snap_date) as snap_date,
       coalesce(i.store_id, s.store_id) as store_id,
       coalesce(i.product_id, s.product_id) as product_id
from {{ ref('dm_inventory_daily') }} i
full outer join {{ ref('stg_in_erp__inventory') }} s
    on i.snap_date = s.snap_date and i.store_id = s.store_id and i.product_id = s.product_id
where i.snap_date is null or s.snap_date is null
    or not (i.qty_on_hand <=> s.qty_on_hand)
    or not (i.qty_reserved <=> s.qty_reserved)
