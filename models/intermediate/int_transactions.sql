{%- set window_start = merge_window_start() %}
{%- set window_start_utc = merge_window_start_utc() %}

{{
    config(
        materialized='incremental'
        , unique_key='transaction_id'
        , incremental_strategy=('merge' if target.type == 'bigquery' else 'delete+insert')
        , on_schema_change='fail'
        , incremental_predicates=(
            [dest_prefix() ~ 'created_at_utc >= ' ~ window_start_utc]
            if window_start_utc else none
        )
        , partition_by=(
            {'field': 'created_at_utc', 'data_type': 'timestamp', 'granularity': 'day'}
            if target.type == 'bigquery' else none
        )
        , cluster_by=(['transaction_id'] if target.type == 'bigquery' else none)
    )
}}

{%- set status_cols = ['authorized', 'captured', 'failed', 'refunded', 'chargeback'] %}
{%- set window_filter = 'created_at_utc >= ' ~ window_start_utc if window_start_utc else none %}
{%- set tx_watermark = incremental_watermark('_last_ingested_at', window_filter) %}
{%- set settlement_watermark = incremental_watermark('_settlement_ingested_at', window_filter) %}

with
    new_events as (
        select *
        from {{ ref('stg_transactions__status_events') }}
        where not is_test
        {%- if is_incremental() %}
            and _ingested_at > {{ tx_watermark }}
        {%- if window_start_utc %}
            and created_at_utc >= {{ window_start_utc }}
        {%- endif %}
        {%- endif %}
    )

    /*
        Repasse com folga de 1 dia: settlement_date está em Brasília e o corte da janela é
        meia-noite UTC; uma venda do primeiro dia da janela pode ter repasse no dia anterior.
    */
    , settlements as (
        select
            settlement_id
            , transaction_ids
            , settlement_date
            , gross_amount_cents
            , fee_amount_cents
            , _ingested_at
        from {{ ref('int_settlements') }}
        {%- if is_incremental() and window_start %}
        where settlement_date >= {{ merge_window_start(margin_days=1) }}
        {%- endif %}
    )

    , settlement_transactions as (
        select
            settlements.settlement_id
            , transaction_id
            , settlements.settlement_date
            , settlements.gross_amount_cents
            , settlements.fee_amount_cents
            , settlements._ingested_at
        from settlements
        {{ cross_join_unnest('settlements.transaction_ids', 'transaction_id') }}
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
        where _ingested_at > {{ settlement_watermark }}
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
        {%- if window_filter %}
            and {{ window_filter }}
        {%- endif %}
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
            transaction_id
            , settlement_id
            , settlement_date
            , gross_amount_cents as settlement_gross_amount_cents
            , fee_amount_cents as settlement_fee_amount_cents
            , _ingested_at as _settlement_ingested_at
        from settlement_transactions
        {%- if is_incremental() %}
        where transaction_id in (select transaction_id from combined)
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
