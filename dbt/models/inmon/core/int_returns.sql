{{ config(
    materialized='table',
    schema='iceberg.inmon_core',
) }}

-- У одной строки заказа может быть несколько частичных возвратов.
select
    return_id,
    order_line_id,
    return_ts,
    qty,
    reason,
    refund_amount
from {{ ref('stg_in_erp__returns') }}
