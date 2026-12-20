{{ config(
    materialized='incremental',
    schema='iceberg.kimball_stage',
    incremental_strategy='dynamic_overwrite',
    partition_by=['_ingest_date'],
    partition_type='Expr',
) }}

-- L4.3 · возвраты — insert-only поток событий (паттерн №8): история не
-- схлопывается, дедупа нет. Watermark+lookback по _ingest_date (день события);
-- dynamic_overwrite атомарно перезаливает дневные партиции -> идемпотентность
-- повторных прогонов.
select
    return_id,
    order_line_id,
    return_ts,
    qty,
    reason,
    refund_amount,
    {{ ingest_metadata('erp', 'return_ts') }}
from {{ source('erp_pg', 'returns') }}
{{ ingest_lookback('return_ts') }}
