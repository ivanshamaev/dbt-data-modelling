{{ config(
    materialized='view',
    schema='iceberg.anchor_core',
    tags=['anchor', 'latest'],
) }}

{{ anchor_view(
    'anc_return', 'return_id',
    attributes=[
        {'model': 'attr_return_ts', 'knot': none, 'as': 'return_ts'},
        {'model': 'attr_return_qty', 'knot': none, 'as': 'qty'},
        {'model': 'attr_return_reason', 'knot': none, 'as': 'reason'},
        {'model': 'attr_return_refund_amount', 'knot': none, 'as': 'refund_amount'},
    ],
    ties=[{'model': 'tie_return_line', 'pk': 'return_id', 'col': 'order_line_id', 'as': 'order_line_id'}]
) }}
