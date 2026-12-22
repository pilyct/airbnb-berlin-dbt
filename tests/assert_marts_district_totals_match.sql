-- Both marts are built from stg_listings and int_listing_activity, so every
-- district must have the same total and active listings in each. A row here
-- means one mart drops or duplicates listings in that district, or has a
-- district the other lacks.

with coverage as (
    select distinct scrape_date, district, district_listings, district_active_listings
    from {{ ref('mart_registration_coverage') }}
),

concentration as (
    select distinct scrape_date, district, district_listings, district_active_listings
    from {{ ref('mart_host_concentration') }}
)

select
    coalesce(c.scrape_date, h.scrape_date) as scrape_date,
    coalesce(c.district, h.district) as district,
    c.district_listings as coverage_listings,
    h.district_listings as concentration_listings,
    c.district_active_listings as coverage_active_listings,
    h.district_active_listings as concentration_active_listings
from coverage as c
full outer join concentration as h
    on c.scrape_date = h.scrape_date
    and c.district = h.district
where c.district_listings is distinct from h.district_listings
    or c.district_active_listings is distinct from h.district_active_listings
