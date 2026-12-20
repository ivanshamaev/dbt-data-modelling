-- Проверяем также акции без версий и несколько актуальных версий.
with current_versions as (
    select *, count(*) over (partition by promo_id) as version_cnt
    from {{ ref('int_promotion_versions') }}
    where is_current
)

select coalesce(v.promo_id, s.promo_id) as promo_id
from current_versions v
full outer join {{ ref('stg_in_crm__promotions') }} s on v.promo_id = s.promo_id
where v.promo_id is null or s.promo_id is null or v.version_cnt <> 1
    or not (v.valid_from <=> s.updated_at)
    or not (v.name <=> s.name)
    or not (v.mechanics <=> s.mechanics)
    or not (v.discount_value <=> s.discount_value)
    or not (v.starts_at <=> s.starts_at)
    or not (v.ends_at <=> s.ends_at)
    or not (v.status <=> s.status)
