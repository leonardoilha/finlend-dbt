{{
    config(
        materialized='incremental'
        , unique_key=['transaction_id', 'status', 'valid_from_utc']
        , incremental_strategy=('merge' if target.type == 'bigquery' else 'delete+insert')
        , on_schema_change='fail'
        , partition_by=(
            {'field': 'valid_from_utc', 'data_type': 'timestamp', 'granularity': 'day'}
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
            {{ subtract_hours("coalesce(max(_last_ingested_at), timestamp '1900-01-01')", lookback) }} as event_watermark
        from {{ this }}
        {%- else %}
        select timestamp '1900-01-01' as event_watermark
        {%- endif %}
    )

    , status_events as (
        select *
        from {{ ref('stg_transactions__status_events') }}
        where not is_test
    )

    , new_events as (
        select
            transaction_id
            , merchant_id
            , status
            , status_rank
            , status_changed_at_utc as valid_from_utc
            , _ingested_at as _first_ingested_at
            , _ingested_at as _last_ingested_at
        from status_events
        where _ingested_at > (select event_watermark from watermarks)
    )

    {%- if is_incremental() %}

    , affected_transactions as (
        select distinct transaction_id
        from new_events
    )

    , existing_events as (
        select
            transaction_id
            , merchant_id
            , status
            , {{ status_rank('status') }} as status_rank
            , valid_from_utc
            , _first_ingested_at
            , _last_ingested_at
        from {{ this }}
        where transaction_id in (select transaction_id from affected_transactions)
    )
    {%- endif %}

    , all_events as (
        select *
        from new_events
        {%- if is_incremental() %}

        union all

        select *
        from existing_events
        {%- endif %}
    )

    /* Uma linha por evento distinto: reentregas (mesmo status e mesmo updated_at) somem aqui. */
    , deduplicated as (
        select
            transaction_id
            , status
            , status_rank
            , valid_from_utc
            , min(merchant_id) as merchant_id
            , min(_first_ingested_at) as _first_ingested_at
            , max(_last_ingested_at) as _last_ingested_at
        from all_events
        group by
            transaction_id
            , status
            , status_rank
            , valid_from_utc
    )

    , intervals as (
        select
            *
            , lead(valid_from_utc) over (
                partition by transaction_id
                order by valid_from_utc, status_rank
            ) as valid_to_utc
            , row_number() over (
                partition by transaction_id
                order by valid_from_utc, status_rank
            ) as status_sequence
        from deduplicated
    )

    , final as (
        select
            {{ dbt.hash(dbt.concat(['transaction_id', "'|'", 'status', "'|'", dbt.safe_cast('valid_from_utc', dbt.type_string())])) }} as status_interval_id
            , transaction_id
            , merchant_id
            , status_sequence
            , status
            , valid_from_utc
            , valid_to_utc
            , valid_to_utc is null as is_current
            , _first_ingested_at
            , _last_ingested_at
        from intervals
    )

select *
from final
