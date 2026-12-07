with
    source as (
        select *
        from {{ source('raw', 'settlements') }}
    )

    , renamed as (
        select
            settlement_id
            , merchant_id
            , transaction_ids
            , {{ array_size('transaction_ids') }} as transaction_count
            , gross_amount_cents
            , fee_amount_cents
            , net_amount_cents
            , settlement_date
            , paid_at as paid_at_utc
            , _ingested_at
        from source
    )

select *
from renamed
