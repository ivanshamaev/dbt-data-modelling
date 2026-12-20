{{ config(
    materialized='incremental',
    schema='iceberg.anchor_stage',
    incremental_strategy='default',
    partition_by=['_ingest_date'],
    partition_type='Expr',
) }}

{{ record_observations(ref('stg_anc_erp__customers'), 'erp__customers') }}
