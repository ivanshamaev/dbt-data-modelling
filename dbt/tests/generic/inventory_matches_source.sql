{% test inventory_matches_source(model, inventory, categories) %}
select
    coalesce(i.snap_date, m.snap_date) as snap_date,
    coalesce(i.store_id, m.store_id) as store_id,
    coalesce(i.product_id, m.product_id) as product_id
from {{ inventory }} i
full outer join {{ model }} m
    on i.snap_date = m.snap_date and i.store_id = m.store_id and i.product_id = m.product_id
left join {{ categories }} c on m.category_id = c.category_id
where i.snap_date is null or m.snap_date is null or c.category_id is null
    or not (i.qty_on_hand <=> m.qty_on_hand)
    or not (i.qty_reserved <=> m.qty_reserved)
    or not (i.qty_on_hand - i.qty_reserved <=> m.qty_available)
    or not (c.name <=> m.category_name)
    or not (c.parent_category_id <=> m.parent_category_id)
{% endtest %}
