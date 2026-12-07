with
    status_events as (
        select _ingested_at
        from {{ ref('stg_transactions__status_events') }}
    )

    , final as (
        select
            1 as reference_id
            , max(_ingested_at) as as_of_utc
        from status_events
    )

select *
from final
