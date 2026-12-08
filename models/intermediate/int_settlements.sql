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
    new_deliveries as (
        select
            settlement_id
            , merchant_id
            , transaction_ids
            , transaction_count
            , gross_amount_cents
            , fee_amount_cents
            , net_amount_cents
            , settlement_date
            , paid_at_utc
            , _ingested_at
        from {{ ref('stg_settlements__deliveries') }}
        {%- if is_incremental() %}
        where _ingested_at > {{ watermark }}
        {%- if window_start %}
            and settlement_date >= {{ window_start }}
        {%- endif %}
        {%- endif %}
    )

    {%- if is_incremental() %}

    , existing_settlements as (
        select
            settlement_id
            , merchant_id
            , transaction_ids
            , transaction_count
            , gross_amount_cents
            , fee_amount_cents
            , net_amount_cents
            , settlement_date
            , paid_at_utc
            , _ingested_at
        from {{ this }}
        where settlement_id in (select settlement_id from new_deliveries)
        {%- if window_start %}
            and settlement_date >= {{ window_start }}
        {%- endif %}
    )
    {%- endif %}

    , all_deliveries as (
        select *
        from new_deliveries
        {%- if is_incremental() %}

        union all

        select *
        from existing_settlements
        {%- endif %}
    )

    /* Reentrega: vale a entrega mais recente; no empate, a que já traz o pagamento. */
    , ranked as (
        select
            *
            , row_number() over (
                partition by settlement_id
                order by _ingested_at desc, paid_at_utc desc nulls last
            ) as delivery_rank
        from all_deliveries
    )

    , final as (
        select
            settlement_id
            , merchant_id
            , transaction_ids
            , transaction_count
            , settlement_date
            , paid_at_utc
            , paid_at_utc is not null as is_paid
            , gross_amount_cents
            , fee_amount_cents
            , net_amount_cents
            , round({{ safe_divide('fee_amount_cents', 'gross_amount_cents') }}, 4) as effective_fee_rate
            , _ingested_at
        from ranked
        where delivery_rank = 1
    )

select *
from final
