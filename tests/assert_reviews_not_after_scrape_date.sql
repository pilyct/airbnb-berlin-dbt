-- A review cannot be dated after the day its listing page was scraped.
-- Returns the reviews that break this rule.
select
    r.listing_id,
    r.review_id,
    r.review_date,
    l.scraped_date
from {{ ref('stg_reviews') }} as r
inner join {{ ref('stg_listings') }} as l
    on r.listing_id = l.listing_id
where r.review_date > l.scraped_date
