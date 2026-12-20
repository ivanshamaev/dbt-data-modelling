{{ config(
    materialized='view',
    schema='iceberg.anchor_marts',
    tags=['anchor', 'mart'],
) }}

select
    i.snap_date,
    i.store_id,
    s.value as store_name,
    i.product_id,
    pc.category_id,
    c.value as category_name,
    cp.parent_category_id,
    i.value as qty_on_hand,
    r.value as qty_reserved,
    i.value - r.value as qty_available
from {{ ref('tie_inventory_on_hand') }} i
inner join {{ ref('tie_inventory_reserved') }} r
    on
        i.store_id = r.store_id
        and i.product_id = r.product_id
        and i.snap_date = r.snap_date
inner join {{ ref('attr_store_name') }} s on i.store_id = s.store_id
inner join {{ ref('tie_product_category') }} pc
    on
        i.product_id = pc.product_id
        and i.snap_date >= pc.valid_from
        and (pc.valid_to is null or i.snap_date < pc.valid_to)
inner join {{ ref('attr_category_name') }} c on pc.category_id = c.category_id
left join {{ ref('tie_category_parent') }} cp on pc.category_id = cp.category_id
