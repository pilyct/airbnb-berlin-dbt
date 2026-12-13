select
    listing_id,
    review_id,
    count(*) as n_rows
from {{ ref('stg_reviews') }}
group by 1, 2
having count(*) > 1