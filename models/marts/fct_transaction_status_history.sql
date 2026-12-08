{%- set window_start = merge_window_start(margin_days=1) %}

{{
    config(
        materialized='incremental'
        , unique_key='status_interval_id'
        , incremental_strategy=('merge' if target.type == 'bigquery' else 'delete+insert')
        , on_schema_change='fail'
        , incremental_predicates=(
            [dest_prefix() ~ 'valid_from_date_brt >= ' ~ window_start]
            if window_start else none
        )
        , partition_by=(
            {'field': 'valid_from_date_brt', 'data_type': 'date', 'granularity': 'day'}
            if target.type == 'bigquery' else none
        )
        , cluster_by=(['transaction_id'] if target.type == 'bigquery' else none)
    )
}}

{%- set watermark = incremental_watermark('_last_ingested_at', 'valid_from_date_brt >= ' ~ window_start if window_start else none) %}

with
    status_intervals as (
        select *
        from {{ ref('int_transaction_status_history') }}
        {%- if is_incremental() and window_start %}
        where valid_from_utc >= {{ merge_window_start_utc() }}
        {%- endif %}
    )

    , affected_transactions as (
        select distinct transaction_id
        from status_intervals
        where _last_ingested_at > {{ watermark }}
    )

    , final as (
        select
            status_intervals.status_interval_id
            , status_intervals.transaction_id
            , status_intervals.merchant_id
            , status_intervals.status_sequence
            , status_intervals.status
            , {{ to_business_tz('status_intervals.valid_from_utc') }} as valid_from_brt
            , {{ to_business_tz('status_intervals.valid_to_utc') }} as valid_to_brt
            , {{ to_business_date('status_intervals.valid_from_utc') }} as valid_from_date_brt
            , status_intervals.is_current
            , status_intervals._first_ingested_at
            , status_intervals._last_ingested_at
        from status_intervals
        inner join affected_transactions
            on status_intervals.transaction_id = affected_transactions.transaction_id
    )

select *
from final
