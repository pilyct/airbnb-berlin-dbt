-- Share of listings with a valid-format registration number, by host size
-- band and activity status. Source of the activity finding in the README.
-- Run: dbt compile, then execute the compiled file in
-- target/compiled/airbnb_berlin/analyses/ against the DuckDB file.
select
    l.host_size_band,
    a.activity_status,
    count(*) as listings,
    round(100.0 * avg((l.license_type = 'registration number')::int), 1) as pct_valid_registration
from {{ ref('stg_listings') }} as l
inner join {{ ref('int_listing_activity') }} as a
    on l.listing_id = a.listing_id
group by 1, 2
order by 1, 2
