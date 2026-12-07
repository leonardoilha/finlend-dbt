{%- set window_start = merge_window_start() %}

{{
    config(
        materialized='incremental'
        , unique_key='settlement_id'
        , incremental_strategy=('merge' if target.type == 'bigquery' else 'delete+insert')
        , on_schema_change='fail'
        , incremental_predicates=(
            [dest_prefix() ~ 'settlement_date >= ' ~ window_start]
            if window_start else none
        )
        , partition_by=(
            {'field': 'settlement_date', 'data_type': 'date', 'granularity': 'day'}
            if target.type == 'bigquery' else none
        )
        , cluster_by=(['merchant_id'] if target.type == 'bigquery' else none)
    )
}}

{%- set watermark = incremental_watermark('_ingested_at', 'settlement_date >= ' ~ window_start if window_start else none) %}

with
    settlements as (
        select *
        from {{ ref('int_settlements') }}
        {%- if is_incremental() %}
        where _ingested_at > {{ watermark }}
        {%- if window_start %}
            and settlement_date >= {{ window_start }}
        {%- endif %}
        {%- endif %}
    )

    , final as (
        select
            settlement_id
            , merchant_id
            , settlement_date
            , {{ to_business_tz('paid_at_utc') }} as paid_at_brt
            , is_paid
            , transaction_count
            , gross_amount_cents
            , fee_amount_cents
            , net_amount_cents
            , {{ cents_to_brl('gross_amount_cents') }} as gross_amount_brl
            , {{ cents_to_brl('fee_amount_cents') }} as fee_amount_brl
            , {{ cents_to_brl('net_amount_cents') }} as net_amount_brl
            , effective_fee_rate
            , _ingested_at
        from settlements
    )

select *
from final
