{# В PostgreSQL доступно только текущее состояние. Сохраняем наблюдения
   в схеме своего контура до расчёта SCD, спутников и атрибутов.
   Сравниваем все поля источника, включая updated_at, без производных ключей.
   Читаем весь локальный снимок, чтобы не пропустить ретроактивные правки. #}
{# Первое поле каждой сущности — её первичный ключ в PostgreSQL. #}
{% macro observation_columns(entity) %}
    {% set fields = {
        'crm__promotions': [
            'promo_id', 'name', 'mechanics', 'discount_value', 'starts_at',
            'ends_at', 'status', 'updated_at'
        ],
        'erp__customers': [
            'customer_id', 'segment', 'city', 'region', 'registered_at',
            'updated_at', 'deleted_at'
        ],
        'erp__order_lines': [
            'order_line_id', 'order_id', 'product_id', 'qty', 'unit_price',
            'discount_pct', 'line_amount', 'updated_at'
        ],
        'erp__orders': [
            'order_id', 'order_no', 'customer_id', 'store_id', 'channel',
            'status', 'order_ts', 'paid_at', 'shipped_at', 'delivered_at',
            'cancelled_at', 'total_amount', 'updated_at'
        ],
        'erp__payments': [
            'payment_id', 'order_id', 'paid_ts', 'method', 'amount',
            'status', 'refunded_amount', 'refunded_at', 'updated_at'
        ],
        'erp__products': [
            'product_id', 'sku', 'category_id', 'brand', 'list_price',
            'is_active', 'launched_at', 'updated_at'
        ],
    } %}
    {{ return(fields[entity]) }}
{% endmacro %}


{% macro record_observations(stage, entity) %}
    {% set columns = observation_columns(entity) %}
    select
        s.{{ columns | join(', s.') }},
        {{ ingest_metadata(entity.split('__')[0], 's.updated_at') }}
    from {{ stage }} s
    {{ exclude_seen_versions(columns) }}
{% endmacro %}
