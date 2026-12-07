{{
    config(
        materialized='incremental'
        , unique_key='status_interval_id'
        , incremental_strategy=('merge' if target.type == 'bigquery' else 'delete+insert')
        , on_schema_change='fail'
        , partition_by=(
            {'field': 'valid_from_date_brt', 'data_type': 'date', 'granularity': 'day'}
            if target.type == 'bigquery' else none
        )
        , cluster_by=(['transaction_id'] if target.type == 'bigquery' else none)
    )
}}

{%- set lookback = var('incremental_lookback_hours') %}

with
    watermarks as (
        {%- if is_incremental() %}
        select
            {{ subtract_hours("coalesce(max(_last_ingested_at), timestamp '1900-01-01')", lookback) }} as watermark
        from {{ this }}
        {%- else %}
        select timestamp '1900-01-01' as watermark
        {%- endif %}
    )

    , status_intervals as (
        select *
        from {{ ref('int_transaction_status_history') }}
    )

    , affected_transactions as (
        select distinct transaction_id
        from status_intervals
        where _last_ingested_at > (select watermark from watermarks)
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
