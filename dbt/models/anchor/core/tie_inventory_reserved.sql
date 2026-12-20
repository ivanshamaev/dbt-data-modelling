{{ config(
    materialized='incremental',
    schema='iceberg.anchor_core',
    incremental_strategy='dynamic_overwrite',
    partition_by=['snap_date'],
    partition_type='Expr',
    tags=['anchor'],
) }}

{{ inventory_measure('qty_reserved') }}
