with
    deliveries as (
        select *
        from {{ ref('stg_settlements__deliveries') }}
    )

    , ranked as (
        select
            *
            , row_number() over (
                partition by settlement_id
                order by _ingested_at desc, paid_at_utc desc nulls last
            ) as delivery_rank
        from deliveries
    )

    , final as (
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
        from ranked
        where delivery_rank = 1
    )

select *
from final
