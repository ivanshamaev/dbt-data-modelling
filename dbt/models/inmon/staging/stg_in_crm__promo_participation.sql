{{ config(
    materialized='incremental',
    schema='iceberg.inmon_stage',
    incremental_strategy='dynamic_overwrite',
    partition_by=['_ingest_date'],
    partition_type='Expr',
) }}

-- L4.3 · промо-участия: insert-only поток, приезжающий с лагом sync_ts (№10).
-- Стыковка конвенций CRM -> канон: безликое `id` -> `participation_id`
-- (приложение B). Сохраняем исходный order_no, включая ~1% номеров без
-- заказа в ERP. Связь с order_id устанавливает int_promo_participation.
select
    id as participation_id,
    promo_id,
    order_no,
    attached_at,
    sync_ts,
    {{ ingest_metadata('crm', 'sync_ts') }}
from {{ source('crm_pg', 'promo_participation') }}
{{ ingest_lookback('sync_ts') }}
