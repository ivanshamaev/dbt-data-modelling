{{ config(
    materialized='view',
    schema='iceberg.anchor_core',
    tags=['anchor', 'latest'],
) }}

{{ anchor_view(
    'anc_payment', 'payment_id',
    attributes=[
        {'model': 'attr_payment_paid_ts', 'knot': none, 'as': 'paid_ts'},
        {'model': 'attr_payment_method', 'knot': none, 'as': 'method'},
        {'model': 'attr_payment_amount', 'knot': none, 'as': 'amount'},
        {'model': 'attr_payment_status', 'knot': none, 'as': 'status'},
        {'model': 'attr_payment_refunded_amount', 'knot': none, 'as': 'refunded_amount'},
        {'model': 'attr_payment_refunded_at', 'knot': none, 'as': 'refunded_at'},
    ],
    ties=[{'model': 'tie_payment_order', 'pk': 'payment_id', 'col': 'order_id', 'as': 'order_id'}]
) }}
