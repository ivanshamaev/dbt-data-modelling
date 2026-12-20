{{ config(
    materialized='table',
    schema='iceberg.anchor_core',
    tags=['anchor'],
) }}

{{ payment_attribute('refunded_amount') }}
