{# Проверяем, что текущее состояние попало в историю ровно один раз,
   в том числе при повторной доставке и NULL в необязательных полях. #}
{% test observed_once(model, stage, entity) %}
    {% set columns = observation_columns(entity) %}
    select s.{{ columns[0] }}
    from {{ stage }} s
    left join {{ model }} t
        on s.{{ columns[0] }} = t.{{ columns[0] }}
        {% for column in columns[1:] %}
            and s.{{ column }} <=> t.{{ column }}
        {% endfor %}
    group by s.{{ columns[0] }}
    having count(*) <> 1 or count(t._loaded_at) <> 1
{% endtest %}
