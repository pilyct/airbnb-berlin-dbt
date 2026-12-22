-- Share of listings with a valid-format registration number, by scrape, host
-- size band and activity status. Source of the activity finding in the README.
-- Run: dbt show --select registration_by_host_size_and_activity --limit 50
select
    l.scrape_date,
    l.host_size_band,
    a.activity_status,
    count(*) as listings,
    round(100.0 * avg((l.license_type = 'registration number')::int), 1) as pct_valid_registration
from {{ ref('stg_listings') }} as l
inner join {{ ref('int_listing_activity') }} as a
    on l.listing_id = a.listing_id
    and l.scrape_date = a.scrape_date
group by 1, 2, 3
order by 1, 2, 3
