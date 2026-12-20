{{ config(
    materialized='incremental',
    schema='iceberg.kimball_stage',
    incremental_strategy='dynamic_overwrite',
    partition_by=['_ingest_date'],
    partition_type='Expr',
) }}

-- L4.3 · инвентарь: periodic snapshot — полный дневной поток (33M строк
-- истории), дедупа нет: PK (snap_date, store_id, product_id) уникален в PostgreSQL
-- по построению. Инкремент по дням; «дыры» матрицы ассортимента сохраняются —
-- это учебный материал KPI №9, а не баг.
select
    snap_date,
    store_id,
    product_id,
    qty_on_hand,
    qty_reserved,
    {{ ingest_metadata('erp', 'snap_date') }}
from {{ source('erp_pg', 'inventory') }}
{{ ingest_lookback('snap_date') }}
