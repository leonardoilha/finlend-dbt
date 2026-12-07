with
    merchants as (
        select *
        from {{ ref('stg_merchants') }}
    )

    , final as (
        select
            merchant_id
            , trade_name
            , legal_name
            , mcc_code
            , merchant_updated_at_utc
        from merchants
    )

select *
from final
