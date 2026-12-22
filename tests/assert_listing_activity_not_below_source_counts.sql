-- Compares the review count and last review date computed from the reviews
-- files with Inside Airbnb's own number_of_reviews and last_review in the
-- listings file of the same scrape.
-- They do not have to be equal: stg_reviews keeps reviews that were deleted
-- later and counts reviews published after the scrape but dated before it,
-- so our numbers can be higher. They can never be lower: that would mean
-- reviews were lost, for example by a broken join or filter.
-- Returns the listings where our numbers are lower.
select
    a.listing_id,
    a.scrape_date,
    a.review_count,
    l.number_of_reviews::int as source_review_count,
    a.last_review_date,
    l.last_review::date as source_last_review
from {{ ref('int_listing_activity') }} as a
inner join {{ source('airbnb', 'listings') }} as l
    on a.listing_id = l.id::bigint
    and a.scrape_date = l._scrape_date
where a.review_count < l.number_of_reviews::int
    or a.last_review_date < l.last_review::date
    or (a.last_review_date is null and l.last_review is not null)
