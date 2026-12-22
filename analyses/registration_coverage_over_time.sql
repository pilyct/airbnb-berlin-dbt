-- Share of listings with a valid-format registration number per scrape, split
-- into listings present in every scrape ("stayed") and all others ("other").
-- If only the total changes, the mix of listings changed, not the hosts'
-- behaviour. Source of the over-time finding in the README.
-- Run: dbt show --select registration_coverage_over_time --output json
with listings as (
    select
        listing_id,
        scrape_date,
        license_type = 'registration number' as has_valid_number,
        -- how many scrapes this listing appears in
        count(*) over (partition by listing_id) as scrapes_seen
    from {{ ref('stg_listings') }}
),

scrapes as (
    select count(distinct scrape_date) as total_scrapes
    from {{ ref('stg_listings') }}
)

select
    l.scrape_date,
    count(*) as listings,
    round(100.0 * avg(l.has_valid_number::int), 1) as pct_valid,
    count(*) filter (where l.scrapes_seen = s.total_scrapes) as stayed_listings,
    round(100.0 * avg(l.has_valid_number::int) filter (where l.scrapes_seen = s.total_scrapes), 1) as stayed_pct_valid,
    count(*) filter (where l.scrapes_seen < s.total_scrapes) as other_listings,
    round(100.0 * avg(l.has_valid_number::int) filter (where l.scrapes_seen < s.total_scrapes), 1) as other_pct_valid
from listings as l
cross join scrapes as s
group by 1
order by 1