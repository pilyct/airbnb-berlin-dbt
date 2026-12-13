-- the grain is (listing_id, review_id) 
-- and that the same review_id can appear on several listings of one host. 
select
        listing_id::bigint as listing_id,
        id::bigint as review_id,
        date::date as review_date,
        reviewer_id::bigint as reviewer_id

from {{ source('airbnb', 'reviews') }}

-- Leave out scrapes listed in the excluded_scrape_dates variable (dbt_project.yml).
where not list_contains({{ var('excluded_scrape_dates', []) }}, _scrape_date::varchar)
