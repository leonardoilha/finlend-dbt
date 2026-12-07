with
    source as (
        select *
        from {{ source('raw', 'transactions') }}
    )

    , renamed as (
        select
            transaction_id
            , merchant_id
            , customer_id
            , cast(amount_cents as bigint) as amount_cents
            , lower(status) as status
            , {{ status_rank('lower(status)') }} as status_rank
            , lower(payment_method) as payment_method
            , created_at as created_at_utc
            , updated_at as status_changed_at_utc
            , {{ json_text('metadata', '$.acquirer') }} as acquirer
            , {{ json_text('metadata', '$.card_brand') }} as card_brand
            , cast({{ json_text('metadata', '$.installments') }} as integer) as installments
            , lower(status) = 'test' as is_test
            , _ingested_at
        from source
    )

select *
from renamed
