{{ config(
    materialized='incremental',
    schema='iceberg.inmon_stage',
    incremental_strategy='default',
    partition_by=['_ingest_date'],
    partition_type='Expr',
) }}

{{ record_observations(ref('stg_in_erp__order_lines'), 'erp__order_lines') }}
