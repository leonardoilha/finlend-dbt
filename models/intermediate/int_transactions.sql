{{
    config(
        materialized='incremental'
        , unique_key='transaction_id'
        , incremental_strategy=('merge' if target.type == 'bigquery' else 'delete+insert')
        , on_schema_change='fail'
        , cluster_by=(['transaction_id'] if target.type == 'bigquery' else none)
    )
}}

{%- set lookback = var('incremental_lookback_hours') %}
{%- set status_cols = ['authorized', 'captured', 'failed', 'refunded', 'chargeback'] %}

with
    watermarks as (
        {%- if is_incremental() %}
        select
            {{ subtract_hours("coalesce(max(_last_ingested_at), timestamp '1900-01-01')", lookback) }} as tx_watermark
            , {{ subtract_hours("coalesce(max(_settlement_ingested_at), timestamp '1900-01-01')", lookback) }} as settlement_watermark
        from {{ this }}
        {%- else %}
        select
            timestamp '1900-01-01' as tx_watermark
            , timestamp '1900-01-01' as settlement_watermark
        {%- endif %}
    )

    , status_events as (
        select *
        from {{ ref('stg_transactions__status_events') }}
    )

    , settlement_transactions as (
        select *
        from {{ ref('stg_settlement_transactions') }}
    )

    , settlements as (
        select
            settlement_id
            , gross_amount_cents
            , fee_amount_cents
        from {{ ref('stg_settlements') }}
    )

    , new_events as (
        select *
        from status_events
        where not is_test
            and _ingested_at > (select tx_watermark from watermarks)
    )

    , new_partials as (
        select
            transaction_id
            , min(merchant_id) as merchant_id
            , min(customer_id) as customer_id
            , min(payment_method) as payment_method
            , min(acquirer) as acquirer
            , min(card_brand) as card_brand
            , min(installments) as installments
            , min(amount_cents) as amount_cents
            , min(created_at_utc) as created_at_utc
            , {{ arg_max_by('status', ['status_changed_at_utc', 'status_rank']) }} as current_status
            , max(status_changed_at_utc) as last_status_changed_at_utc
            {%- for s in status_cols %}
            , min(case when status = '{{ s }}' then status_changed_at_utc end) as {{ s }}_at_utc
            {%- endfor %}
            , min(_ingested_at) as _first_ingested_at
            , max(_ingested_at) as _last_ingested_at
        from new_events
        group by transaction_id
    )

    {%- if is_incremental() %}

    , affected_transactions as (
        select transaction_id
        from new_partials

        union distinct

        select transaction_id
        from settlement_transactions
        where _ingested_at > (select settlement_watermark from watermarks)
    )

    , existing_partials as (
        select
            transaction_id
            , merchant_id
            , customer_id
            , payment_method
            , acquirer
            , card_brand
            , installments
            , amount_cents
            , created_at_utc
            , current_status
            , last_status_changed_at_utc
            {%- for s in status_cols %}
            , {{ s }}_at_utc
            {%- endfor %}
            , _first_ingested_at
            , _last_ingested_at
        from {{ this }}
        where transaction_id in (select transaction_id from affected_transactions)
    )
    {%- endif %}

    , all_partials as (
        select *
        from new_partials
        {%- if is_incremental() %}

        union all

        select *
        from existing_partials
        {%- endif %}
    )

    , combined as (
        select
            transaction_id
            , min(merchant_id) as merchant_id
            , min(customer_id) as customer_id
            , min(payment_method) as payment_method
            , min(acquirer) as acquirer
            , min(card_brand) as card_brand
            , min(installments) as installments
            , min(amount_cents) as amount_cents
            , min(created_at_utc) as created_at_utc
            , {{ arg_max_by('current_status', ['last_status_changed_at_utc', status_rank('current_status')]) }} as current_status
            , max(last_status_changed_at_utc) as last_status_changed_at_utc
            {%- for s in status_cols %}
            , min({{ s }}_at_utc) as {{ s }}_at_utc
            {%- endfor %}
            , min(_first_ingested_at) as _first_ingested_at
            , max(_last_ingested_at) as _last_ingested_at
        from all_partials
        group by transaction_id
    )

    /*
        Repasse da transação. Busca na ponte inteira: o repasse pode ter chegado ANTES da
        transação (no lote 1 há 17 transações cujo repasse chega antes delas). Bruto e taxa
        do repasse ficam aqui só para fct_transactions estimar a taxa em risco. Não vão para
        o fato: repetidas por transação, voltaria o fan-out do legado.
    */
    , settlement_links as (
        select
            settlement_transactions.transaction_id
            , settlement_transactions.settlement_id
            , settlement_transactions.settlement_date
            , settlements.gross_amount_cents as settlement_gross_amount_cents
            , settlements.fee_amount_cents as settlement_fee_amount_cents
            , settlement_transactions._ingested_at as _settlement_ingested_at
        from settlement_transactions
        inner join settlements
            on settlement_transactions.settlement_id = settlements.settlement_id
        {%- if is_incremental() %}
        where settlement_transactions.transaction_id in (select transaction_id from combined)
        {%- endif %}
    )

    , final as (
        select
            combined.transaction_id
            , combined.merchant_id
            , combined.customer_id
            , combined.payment_method
            , combined.acquirer
            , combined.card_brand
            , combined.installments
            , combined.amount_cents
            , combined.current_status
            , combined.created_at_utc
            {%- for s in status_cols %}
            , combined.{{ s }}_at_utc
            {%- endfor %}
            , combined.last_status_changed_at_utc
            , settlement_links.settlement_id
            , settlement_links.settlement_date
            , settlement_links.settlement_gross_amount_cents
            , settlement_links.settlement_fee_amount_cents
            , combined._first_ingested_at
            , combined._last_ingested_at
            , settlement_links._settlement_ingested_at
        from combined
        left join settlement_links
            on combined.transaction_id = settlement_links.transaction_id
    )

select *
from final
