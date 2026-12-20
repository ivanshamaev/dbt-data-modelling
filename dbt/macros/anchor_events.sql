{# Для неизменяемых ключей сохраняем первое время загрузки. В staging возвратов
   _loaded_at может меняться при перезаписи партиции. #}
{% macro anchor_identity(stage, pk) -%}
select
    s.{{ pk }},
    now() as insert_time
from {{ stage }} s
    {% if is_incremental() %}
        left anti join {{ this }} a on s.{{ pk }} = a.{{ pk }}
    {% endif %}
{% endmacro %}


{# Возвраты неизменяемы. Каждому событию соответствует одно значение атрибута. #}
{% macro return_attribute(column) %}
select
    r.return_id,
    r.{{ column }} as value,
    r.return_ts as valid_from,
    a.insert_time,
    cast(null as datetime) as superseded_time
from {{ ref('stg_anc_erp__returns') }} r
inner join {{ ref('anc_return') }} a on r.return_id = a.return_id
{% endmacro %}


{# Платёж может меняться несколько раз в день. Исправление с тем же
   updated_at закрывает предыдущее утверждение об этом моменте. #}
{% macro payment_attribute(column) %}
select
    payment_id,
    {{ column }} as value,
    updated_at as valid_from,
    _loaded_at as insert_time,
    lead(_loaded_at) over (
        partition by payment_id, updated_at
        order by _loaded_at
    ) as superseded_time
from {{ ref('obs_anc_erp__payments') }}
{% endmacro %}


{# Одна мера на связь магазин–товар–день. На Iceberg подставляем границу
   партиций литералом, чтобы не читать при INSERT OVERWRITE целевую таблицу. #}
{% macro inventory_measure(column) -%}
select
    snap_date,
    store_id,
    product_id,
    {{ column }} as value
from {{ ref('stg_anc_erp__inventory') }}
    {% if is_incremental() %}
        {% if var('reload_from_date', none) %}
            where snap_date >= cast('{{ var("reload_from_date") }}' as date)
        {% else %}
        {% set wm = run_query('select max(snap_date) from ' ~ this).columns[0].values()[0] or '1970-01-01' %}
            where snap_date > cast('{{ wm }}' as date) - interval {{ var('lookback_days', 3) }} day
        {% endif %}
    {% endif %}
{% endmacro %}
