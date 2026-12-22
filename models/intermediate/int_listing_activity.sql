-- Review activity per listing per scrape. Grain: one row per
-- (listing_id, scrape_date), same as stg_listings.
-- Each scrape counts only reviews dated on or before that listing's
-- scraped_date, so older scrapes are not credited with later reviews.
-- The left join keeps listings without reviews. The activity rule is
-- explained in README > Modelling decisions.

with listings as (
    select
        listing_id,
        scrape_date,
        scraped_date
    from {{ ref('stg_listings') }}
),

activity as (
    select
        l.listing_id,
        l.scrape_date,
        l.scraped_date,
        max(r.review_date) as last_review_date,
        -- count(r.review_id), not count(*): a listing without reviews still
        -- gets one row of nulls from the left join, which count(*) would count
        count(r.review_id) as review_count
    from listings as l
    left join {{ ref('stg_reviews') }} as r
        on l.listing_id = r.listing_id
        -- in the join, not in a where: a where would drop the listings
        -- without reviews and turn this into an inner join
        and r.review_date <= l.scraped_date
    group by 1, 2, 3
)

select
    listing_id,
    scrape_date,
    scraped_date,
    last_review_date,
    review_count,
    scraped_date - last_review_date as days_since_last_review,
    case
        when last_review_date is null then 'no reviews'
        when scraped_date - last_review_date <= {{ var('active_review_window_days') }} then 'active'
        else 'inactive'
    end as activity_status
from activity
