{{ config(
    materialized='view',
    schema='iceberg.vault_marts',
    tags=['vault', 'mart'],
) }}

-- Принадлежность товара категории на день снимка, название по последнему справочнику.
with categories as (
    select
        category_hk,
        name,
        parent_category_id,
        row_number() over (
            partition by category_hk
            order by load_ts desc
        ) as rn
    from {{ ref('s_category_erp') }}
)

select
    i.snap_date,
    s.store_id,
    p.product_id,
    h.category_id,
    c.name as category_name,
    c.parent_category_id,
    i.qty_on_hand,
    i.qty_reserved,
    i.qty_on_hand - i.qty_reserved as qty_available
from {{ ref('s_inventory_daily') }} i
inner join {{ ref('h_store') }} s on i.store_hk = s.store_hk
inner join {{ ref('h_product') }} p on i.product_hk = p.product_hk
inner join {{ ref('b_product_categories') }} pc
    on
        i.product_hk = pc.product_hk
        and i.snap_date >= pc.valid_from
        and (pc.valid_to is null or i.snap_date < pc.valid_to)
inner join {{ ref('h_category') }} h on pc.category_id = h.category_id
inner join categories c on h.category_hk = c.category_hk and c.rn = 1
