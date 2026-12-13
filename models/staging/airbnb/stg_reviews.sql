-- Grain: one row per (listing_id, review_id). The same review_id can appear
-- on several listings of one host.
-- Each scrape's reviews file repeats all older reviews, so the qualify below
-- keeps each review once, from the first included scrape that contained it.
select
        listing_id::bigint as listing_id,
        id::bigint as review_id,
        date::date as review_date,
        reviewer_id::bigint as reviewer_id,
        _scrape_date as first_seen_scrape_date

from {{ source('airbnb', 'reviews') }}

-- Leave out scrapes listed in the excluded_scrape_dates variable (dbt_project.yml).
where not list_contains({{ var('excluded_scrape_dates', []) }}, _scrape_date::varchar)

qualify row_number() over (
    partition by listing_id, id
    order by _scrape_date
) = 1
