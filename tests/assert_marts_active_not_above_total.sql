-- Active listings are a subset of all listings, so no mart row can have
-- more active listings than listings. Returns the rows that break this.
select
    'mart_host_concentration' as mart,
    district,
    host_size_band as category,
    listings,
    active_listings
from {{ ref('mart_host_concentration') }}
where active_listings > listings

union all

select
    'mart_registration_coverage' as mart,
    district,
    license_type as category,
    listings,
    active_listings
from {{ ref('mart_registration_coverage') }}
where active_listings > listings
