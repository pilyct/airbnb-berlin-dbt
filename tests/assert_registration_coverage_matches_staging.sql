with mart as (
    select
        coalesce(sum(listings), 0) as mart_listings,
        coalesce(sum(active_listings), 0) as mart_active
    from {{ ref('mart_registration_coverage') }}
),

activity as (
    select
        count(*) filter (where activity_status = 'active') as int_active
    from {{ ref('int_listing_activity') }}
),

stg as (
    select count(*) as stg_listings
    from {{ ref('stg_listings') }}
)

select
    mart_listings,
    stg_listings,
    mart_active,
    int_active
from mart
cross join stg
cross join activity
where mart_listings <> stg_listings
    or mart_active <> int_active
