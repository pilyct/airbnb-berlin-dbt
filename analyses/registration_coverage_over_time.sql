-- Share of listings with a valid-format registration number per scrape, split
-- into listings present in every scrape ("stayed") and all others ("other").
-- The same comparison for active listings: all of them ("active") and those
-- active in every scrape ("always_active").
-- If only the total changes, the mix of listings changed, not the hosts'
-- behaviour. Source of the over-time finding in the README.
-- Run: dbt show --select registration_coverage_over_time --output json
with listings as (
    select
        l.listing_id,
        l.scrape_date,
        l.license_type = 'registration number' as has_valid_number,
        a.activity_status = 'active' as is_active,
        -- how many scrapes this listing appears in
        count(*) over (partition by l.listing_id) as scrapes_seen,
        -- in how many of them it was active
        count(*) filter (where a.activity_status = 'active') over (partition by l.listing_id) as scrapes_active
    from {{ ref('stg_listings') }} as l
    inner join {{ ref('int_listing_activity') }} as a
        on l.listing_id = a.listing_id
        and l.scrape_date = a.scrape_date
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
    round(100.0 * avg(l.has_valid_number::int) filter (where l.scrapes_seen < s.total_scrapes), 1) as other_pct_valid,
    count(*) filter (where l.is_active) as active_listings,
    round(100.0 * avg(l.has_valid_number::int) filter (where l.is_active), 1) as active_pct_valid,
    count(*) filter (where l.scrapes_active = s.total_scrapes) as always_active_listings,
    round(100.0 * avg(l.has_valid_number::int) filter (where l.scrapes_active = s.total_scrapes), 1) as always_active_pct_valid
from listings as l
cross join scrapes as s
group by 1
order by 1