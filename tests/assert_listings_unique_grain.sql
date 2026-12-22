select
    listing_id,
    scrape_date,
    count(*) as n_rows
from {{ ref('stg_listings') }}
group by 1, 2
having count(*) > 1