with stg as (
    select 
        l.*,
        r.activity_status
    from {{ ref('stg_listings') }} as l
    left join {{ ref('int_listing_activity')}} as r
        on l.listing_id = r.listing_id
        and l.scrape_date = r.scrape_date
),

by_district as (
    select 
        scrape_date,
        district, 
        license_type, 
        count(*) as listings,
        count(*) filter (where activity_status = 'active') as active_listings
    from stg
    group by 1, 2, 3
),

shares_with_totals as (
    select
        scrape_date,
        district,
        license_type,
        listings,
        sum(listings) over (partition by scrape_date, district) as district_listings,
        active_listings,
        sum(active_listings) over (partition by scrape_date, district) as district_active_listings
    from by_district
)

select
    scrape_date,
    district,
    license_type,
    listings,
    district_listings,
    round(100.00 * listings / district_listings, 2) as share_of_district,
    active_listings,
    district_active_listings,
    round(100.00 * active_listings / nullif(district_active_listings, 0), 2) as share_of_district_active
from shares_with_totals