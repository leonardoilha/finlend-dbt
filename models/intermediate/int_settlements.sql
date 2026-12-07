with
    settlements as (
        select *
        from {{ ref('stg_settlements') }}
    )

    , final as (
        select
            settlement_id
            , merchant_id
            , settlement_date
            , paid_at_utc
            , paid_at_utc is not null as is_paid
            , transaction_count
            , gross_amount_cents
            , fee_amount_cents
            , net_amount_cents
            , round({{ safe_divide('fee_amount_cents', 'gross_amount_cents') }}, 4) as effective_fee_rate
            , _ingested_at
        from settlements
    )

select *
from final
