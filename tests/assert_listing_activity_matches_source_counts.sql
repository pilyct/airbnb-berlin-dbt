-- The review count and last review date computed from the reviews file
-- must match Inside Airbnb's own number_of_reviews and last_review columns
-- in the listings file. Returns the listings where they differ.
select
    a.listing_id,
    a.review_count,
    l.number_of_reviews::int as source_review_count,
    a.last_review_date,
    l.last_review::date as source_last_review
from {{ ref('int_listing_activity') }} as a
inner join {{ source('airbnb', 'listings') }} as l
    on a.listing_id = l.id::bigint
where a.review_count <> l.number_of_reviews::int
   or a.last_review_date is distinct from l.last_review::date
