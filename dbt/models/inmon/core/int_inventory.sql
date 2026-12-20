{{ config(
    materialized='incremental',
    schema='iceberg.inmon_core',
    incremental_strategy='dynamic_overwrite',
    partition_by=['snap_date'],
    partition_type='Expr',
) }}

select
    snap_date,
    store_id,
    product_id,
    qty_on_hand,
    qty_reserved
from {{ ref('stg_in_erp__inventory') }}
{%- if is_incremental() %}
    {% if var('reload_from_date', none) %}
        where snap_date >= cast('{{ var("reload_from_date") }}' as date)
    {% else %}
    {%- set wm = run_query('select max(snap_date) from ' ~ this).columns[0].values()[0] or '1970-01-01' %}
    where snap_date > cast('{{ wm }}' as date) - interval {{ var('lookback_days', 3) }} day
    {% endif %}
{%- endif %}
