with listings as (
    select
        listing_id,
        scraped_date
    from {{ ref('stg_listings') }}
),

reviews_per_listing as (
    select
        listing_id,
        max(review_date) as last_review_date,
        count(*) as review_count
    from {{ ref('stg_reviews') }}
    group by 1
),

joined as (
    select
        l.listing_id,
        l.scraped_date,
        r.last_review_date,
        coalesce(r.review_count, 0) as review_count, 
        l.scraped_date - r.last_review_date as days_since_last_review
    from listings as l
    left join reviews_per_listing as r
        on l.listing_id = r.listing_id
)

select *, 
    case
        when last_review_date is null then 'no reviews'
        when days_since_last_review <= {{ var('active_review_window_days') }} then 'active'
        else 'inactive'
    end as activity_status
from joined

