with
    merchants as (
        select *
        from {{ ref('int_merchants') }}
    )

    , final as (
        select
            merchant_id
            , trade_name
            , legal_name
            , mcc_code
            , {{ to_business_tz('merchant_updated_at_utc') }} as merchant_updated_at_brt
        from merchants
    )

select *
from final
