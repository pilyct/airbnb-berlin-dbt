select
    scrape_date,
    district,
    sum(share_of_district) as total_share,
    sum(share_of_district_active) as total_active_share
from {{ ref('mart_registration_coverage') }}
group by 1, 2
-- condition: the sum is more than 0.05 away from 100
having abs(sum(share_of_district) - 100) > 0.05
    or abs(sum(share_of_district_active) - 100) > 0.05
