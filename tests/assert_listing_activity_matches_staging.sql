-- Every listing in stg_listings must appear in int_listing_activity.
-- Catches the left join turning into an inner join and dropping
-- listings that have no reviews.
with activity as (
    select count(*) as activity_listings
    from {{ ref('int_listing_activity') }}
),

stg as (
    select count(*) as stg_listings
    from {{ ref('stg_listings') }}
)

select
    activity_listings,
    stg_listings
from activity
cross join stg
where activity_listings <> stg_listings
