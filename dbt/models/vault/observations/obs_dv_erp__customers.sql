{{ config(
    materialized='incremental',
    schema='iceberg.vault_stage',
    incremental_strategy='default',
    partition_by=['_ingest_date'],
    partition_type='Expr',
) }}

{{ record_observations(ref('stg_dv_erp__customers'), 'erp__customers') }}
