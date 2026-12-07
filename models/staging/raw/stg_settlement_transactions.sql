with
    settlements as (
        select *
        from {{ ref('stg_settlements') }}
    )

    , exploded as (
        select
            settlements.settlement_id
            , settlements.merchant_id
            , transaction_id
            , settlements.settlement_date
            , settlements._ingested_at
        from settlements
        {{ cross_join_unnest('settlements.transaction_ids', 'transaction_id') }}
    )

select *
from exploded
