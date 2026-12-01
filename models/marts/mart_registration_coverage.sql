with stg as (
    select * from {{ ref('stg_listings') }}
),

by_district as (
    select district, license_type, count(*) as listings
    from stg
    group by 1, 2
),

shares_with_totals as (
    select
        district,
        license_type,
        listings,
        sum(listings) over (partition by district) as district_listings
    from by_district
)

select
    district,
    license_type,
    listings,
    district_listings,
    round(100.00 * listings / district_listings, 2) as share_of_district
from shares_with_totals