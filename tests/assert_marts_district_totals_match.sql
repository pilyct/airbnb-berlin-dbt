-- Both marts are built from stg_listings, so every district must have the
-- same total number of listings in each. A row here means one mart drops or
-- duplicates listings in that district, or has a district the other lacks.

with coverage as (
    select distinct district, district_listings
    from {{ ref('mart_registration_coverage') }}
),

concentration as (
    select distinct district, district_listings
    from {{ ref('mart_host_concentration') }}
)

select
    coalesce(c.district, h.district) as district,
    c.district_listings as coverage_listings,
    h.district_listings as concentration_listings
from coverage as c
full outer join concentration as h
    on c.district = h.district
where c.district_listings is distinct from h.district_listings
