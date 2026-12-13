-- A review cannot be dated after the last day its listing page was scraped.
-- A listing appears once per scrape, so compare with its latest scraped_date.
-- Returns the reviews that break this rule.
with latest_scrape as (
    select
        listing_id,
        max(scraped_date) as scraped_date
    from {{ ref('stg_listings') }}
    group by 1
)

select
    r.listing_id,
    r.review_id,
    r.review_date,
    l.scraped_date
from {{ ref('stg_reviews') }} as r
inner join latest_scrape as l
    on r.listing_id = l.listing_id
where r.review_date > l.scraped_date
