{# История назначений категории. Первая известная категория действует и до
   начала наблюдений. В один день выбираем последнее изменение товара. #}
{% macro category_intervals(history, product, business_time, observed_time) %}
with ranked as (
    select
        {{ product }},
        category_id,
        cast({{ business_time }} as date) as effective_date,
        row_number() over (
            partition by {{ product }}, cast({{ business_time }} as date)
            order by {{ business_time }} desc, {{ observed_time }} desc
        ) as rn
    from {{ history }}
)

select
    {{ product }},
    category_id,
    case
        when row_number() over (partition by {{ product }} order by effective_date) = 1
            then date '1970-01-01'
        else effective_date
    end as valid_from,
    lead(effective_date) over (partition by {{ product }} order by effective_date) as valid_to
from ranked
where rn = 1
{% endmacro %}
