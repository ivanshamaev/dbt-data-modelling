{{ config(
    materialized='table',
    schema='iceberg.kimball_stage',
) }}

select
    category_id,
    parent_category_id,
    name,
    {{ hash_key('category_id') }} as category_key
from {{ source('erp_pg', 'categories') }}
