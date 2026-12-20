{{ config(
    materialized='view',
    schema='iceberg.inmon_marts',
    tags=['inmon', 'mart'],
) }}

-- Категория товара на день снимка. Пропуски в ассортименте сохраняются.
select
    i.snap_date,
    i.store_id,
    s.name as store_name,
    i.product_id,
    p.sku,
    c.category_id,
    c.name as category_name,
    i.qty_on_hand,
    i.qty_reserved,
    i.qty_on_hand - i.qty_reserved as qty_available
from {{ ref('int_inventory') }} i
inner join {{ ref('int_stores') }} s
    on i.store_id = s.store_id
inner join {{ ref('int_products') }} p
    on i.product_id = p.product_id
inner join {{ ref('int_product_categories') }} pc
    on
        i.product_id = pc.product_id
        and i.snap_date >= pc.valid_from
        and (i.snap_date < pc.valid_to or pc.valid_to is null)
inner join {{ ref('int_categories') }} c
    on pc.category_id = c.category_id
