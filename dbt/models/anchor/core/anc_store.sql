{{ config(
    materialized='incremental',
    schema='iceberg.anchor_core',
    incremental_strategy='default',
    tags=['anchor'],
) }}

{{ anchor_identity(ref('stg_anc_erp__stores'), 'store_id') }}
