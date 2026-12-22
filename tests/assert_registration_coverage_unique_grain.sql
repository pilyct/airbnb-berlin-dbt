select
    scrape_date,
    district,
    license_type,
    count(*) as n_rows
from {{ ref('mart_registration_coverage') }}
group by 1, 2, 3
having count(*) > 1