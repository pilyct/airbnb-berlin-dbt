# Berlin Short-Term Rentals: an analytics pipeline with dbt + DuckDB

![dbt](https://img.shields.io/badge/dbt_Core-1.12-FF694B?logo=dbt&logoColor=white)
![DuckDB](https://img.shields.io/badge/DuckDB-1.5-FFF000?logo=duckdb&logoColor=black)
![Python](https://img.shields.io/badge/Python-3-3776AB?logo=python&logoColor=white)
[![dbt CI](https://github.com/pilyct/airbnb-berlin-dbt/actions/workflows/dbt-ci.yml/badge.svg?branch=main)](https://github.com/pilyct/airbnb-berlin-dbt/actions/workflows/dbt-ci.yml)

An end-to-end analytics engineering project built on public data from [Inside Airbnb](https://insideairbnb.com/get-the-data/) (Berlin scrape of 2026-09-19, licensed [CC BY 4.0](http://creativecommons.org/licenses/by/4.0/)). It turns the raw listing files into tested, documented tables that answer two questions: **who supplies short-term rentals in each Berlin district, and how many listings show a valid Berlin registration number?**

> **Status:** ingestion, staging (listings and reviews), a review-based activity layer and both marts are done, documented and tested. See [Roadmap](#roadmap) for next steps.

## TL;DR

- **What:** a dbt project that loads about 12,400 Berlin Airbnb listings (plus about 700,000 reviews) into DuckDB, cleans both in a staging layer, derives a review-based activity status per listing, and aggregates them into business-facing marts by district.
- **Stack:** Python (ingestion), DuckDB (warehouse), dbt Core (transformation, testing, documentation), SQL.
- **Skills shown:** layered modelling (raw → staging → intermediate → marts), generic and custom data tests, rule-based classification of messy free-text data, privacy-aware design, and written-down modelling decisions.
- **Headline finding:** large hosts (10+ listings) are about 1% of hosts but run about 16% of listings. Only 3% of their listings show a valid-format registration number, against 46% for single-listing hosts. Inactive listings do not explain the gap: among active listings (reviewed in the last year) it widens to 77% against 4%.

## Business context

Since 1 August 2018, Berlin's _Zweckentfremdungsverbot_ (the law against using housing for other purposes) requires hosts who offer a flat as a holiday rental to show a **registration number** in their listing, for example on online platforms. The district office (_Bezirksamt_) issues the number.

The Inside Airbnb data has a free-text `license` field for each listing, plus every review the listing has received. This project uses them to answer:

1. **Host concentration:** in each district, what share of listings belongs to single-listing hosts and what share to large hosts?
2. **Registration coverage:** in each district, what share of listings shows a valid-format registration number, and what do the others show instead (nothing, an exemption, company details, placeholders)?
3. **Activity:** are listings without a registration number mostly old, abandoned ones, or are they still being rented? Reviews give the activity signal: a listing reviewed in the last year counts as **active**.

All three are reported at **district (Bezirk) level** (12 districts).

## Key findings (snapshot 2026-09-19)

**Who supplies the listings**

| Host size band | Hosts | Listings | Share of listings |
| -------------- | ----: | -------: | ----------------: |
| 1 listing      | 6,630 |    6,630 |             53.6% |
| 2–4 listings   |   985 |    2,393 |             19.3% |
| 5–9 listings   |   223 |    1,416 |             11.4% |
| 10+ listings   |    85 |    1,937 |             15.7% |

**What the license field contains**

| License type                               | Listings | Share |
| ------------------------------------------ | -------: | ----: |
| Valid-format registration number           |    4,278 | 34.6% |
| Missing                                    |    4,040 | 32.6% |
| Legal entity details (company template)    |    2,351 | 19.0% |
| Private individual details (name template) |    1,591 | 12.9% |
| Exempt                                     |       75 |  0.6% |
| Other (placeholders, typos)                |       41 |  0.3% |

**What stands out**

- **Registration coverage falls as host size grows:** 46% of single-listing hosts' listings show a valid-format number, against 39% (2–4), 17% (5–9) and **3% (10+)**. Of the 1,937 listings from 10+ hosts, 1,110 (57%) show legal entity details instead.
- **The central districts have both the most large-host supply and the lowest coverage.** Mitte has 22.5% of listings from 10+ hosts and 28.8% coverage. Charlottenburg-Wilmersdorf has 20.3% and 28.4%. Marzahn-Hellersdorf has the highest coverage, at 49.1%. Counting only active listings, Charlottenburg-Wilmersdorf (37.7%) and Mitte (40.0%) are still the lowest, and Neukölln is the highest (63.8%).
- **Inactive listings do not explain large hosts' low coverage.** About 56% of listings are active. Counting only active listings, coverage rises from 34.6% to 47.9% overall, but for large hosts it barely moves:

  | Host size band | Valid number, all listings | Valid number, active listings |
  | -------------- | -------------------------: | ----------------------------: |
  | 1 listing      |                      45.8% |                         76.9% |
  | 2–4 listings   |                      39.0% |                         45.7% |
  | 5–9 listings   |                      17.0% |                         18.3% |
  | 10+ listings   |                       3.4% |                          3.9% |

  Many single-listing hosts' unregistered listings are old or have never been reviewed. Large hosts' listings are mostly active and still unregistered. Source query: [`analyses/registration_by_host_size_and_activity.sql`](analyses/registration_by_host_size_and_activity.sql).

## Architecture

```mermaid
flowchart LR
    A["Inside Airbnb<br/>listings.csv.gz<br/>reviews.csv.gz<br/>neighbourhoods.csv"] -->|scripts/load_raw.py| B[("DuckDB<br/>schema raw<br/>all VARCHAR")]
    B --> C["stg_listings<br/>(view)"]
    B --> R["stg_reviews<br/>(view)"]
    C --> I["int_listing_activity<br/>(view)"]
    R --> I
    C --> D["mart_host_concentration<br/>(table)"]
    C --> E["mart_registration_coverage<br/>(table)"]
    I --> D
    I --> E
    D -.-> T["dbt tests"]
    E -.-> T
    C -.-> T
    R -.-> T
    I -.-> T
```

| Layer        | Model                                               | Materialization       | Grain                                 | Purpose                                                                                                            |
| ------------ | --------------------------------------------------- | --------------------- | ------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| Raw          | `raw.listings`, `raw.reviews`, `raw.neighbourhoods` | table (Python loader) | one row per file row                  | Exact copy of the source files, every column `VARCHAR`, plus `_source_file`, `_scrape_date`, `_loaded_at` metadata |
| Staging      | `stg_listings`                                      | view                  | one row per listing                   | Casts types, renames columns, and derives `scraped_date`, `host_size_band` and `license_type`                      |
| Staging      | `stg_reviews`                                       | view                  | one row per review on a listing       | Casts types; leaves out reviewer names and comments                                                                |
| Intermediate | `int_listing_activity`                              | view                  | one row per listing                   | Last review date, review count and `activity_status` (active, inactive, no reviews)                                |
| Marts        | `mart_host_concentration`                           | table                 | one row per district × host size band | Listings, active listings and their shares of the district per host size band                                      |
| Marts        | `mart_registration_coverage`                        | table                 | one row per district × license type   | Listings, active listings and their shares of the district per license type                                        |

The **grain** column says what one row of each table stands for.

**Why this shape:**

- **Raw is all text.** Loading everything as `VARCHAR` keeps raw exactly as the file had it. Every type cast happens in staging, where dbt can see and test it.
- **Business rules live in staging, marts only aggregate.** "What counts as a valid registration" is defined once, so both marts use the same definition.
- **An intermediate layer only where sources meet.** Each staging model reads one source. Listing activity needs listings and reviews together, so it lives in `int_listing_activity`, and both marts reuse it.
- **No facts and dimensions.** Two aggregate tables answer the questions, so there is no dimensional layer.

## Data quality and testing

`dbt build` runs every model and its tests together, in dependency order.

**Generic tests (YAML)**

- `unique` + `not_null` on the `stg_listings` and `int_listing_activity` primary keys.
- `relationships` from `stg_reviews.listing_id` to `stg_listings`: every review belongs to a known listing.
- `accepted_values` on every derived category (`district`, `host_size_band`, `license_type`, `activity_status`). If a new district spelling or a new category appears in a future snapshot, the build fails instead of quietly producing a wrong report.

**Custom (singular) tests in [`tests/`](tests/)**

| Test                                             | What it protects against                                                                                        |
| ------------------------------------------------ | --------------------------------------------------------------------------------------------------------------- |
| `assert_reviews_unique_grain`                    | The same review appearing twice on the same listing in `stg_reviews`                                            |
| `assert_reviews_not_after_scrape_date`           | Reviews dated after their own listing's `scraped_date`                                                          |
| `assert_listing_activity_matches_staging`        | Listings dropped from `int_listing_activity`, for example listings with no reviews lost in the join             |
| `assert_listing_activity_matches_source_counts`  | Review counts or last review dates that differ from Inside Airbnb's own `number_of_reviews` and `last_review`   |
| `assert_host_concentration_unique_grain`         | Duplicate district × band rows, for example from a bad join or group-by                                         |
| `assert_host_concentration_shares_sum_to_100`    | Percentages (all and active listings) that don't add up per district (tolerance 0.05 for rounding)              |
| `assert_host_concentration_matches_staging`      | Listings or active listings lost or double-counted between the models it is built from and the mart             |
| `assert_registration_coverage_unique_grain`      | Duplicate district × license type rows                                                                          |
| `assert_registration_coverage_shares_sum_to_100` | License type percentages (all and active listings) that don't add up per district (tolerance 0.05 for rounding) |
| `assert_registration_coverage_matches_staging`   | Listings or active listings lost or double-counted between the models it is built from and the mart             |
| `assert_marts_district_totals_match`             | The two marts disagreeing on a district's total or active listings, or a district present in only one of them   |
| `assert_marts_active_not_above_total`            | A mart row with more active listings than listings                                                              |

## Modelling decisions

- **Reporting grain:** district (12), not neighbourhood (137 neighbourhoods have listings).
- **Host size bands:** 1, 2–4, 5–9, 10+ listings per host.
- **Valid registration:** only `license_type = 'registration number'` counts as valid. `legal entity`, `private individual`, `other` and `missing` do not. `exempt` (75 listings) is not counted as valid either, because there is no number to check.
- **Strict format rule:** a value counts as a registration number only if the _whole_ value matches the Berlin format `NN/A/AA/NNNNNN-NN` (anchored regex, case-insensitive). This rejects typos such as `01-Z-NA-OO4O70-15` and all-digit placeholders such as `12/3/45/678910-11` (both go to `other`).
- **Classification order is explicit:** missing → exempt → registration number → legal entity → private individual → other. The first match wins, so every listing lands in exactly one category.
- **Privacy by design:** the raw `license` text is read in staging to classify it but is **never selected**, because it can contain names of private individuals.
- **Listing activity:** each listing gets one `activity_status`, measured from its own `scraped_date`. Checked in this order: `no reviews` (the listing has never been reviewed), `active` (last review 365 days or less before `scraped_date`), `inactive` (last review more than 365 days before). The window is the dbt variable `active_review_window_days` in `dbt_project.yml`.
  - **Why 365 days:** most listings are clearly on one side. 47% had a review in the last 90 days, while 20% have had none for 2+ years and 18% have none at all. Only about 10% fall between 91 and 365 days, so the exact threshold moves the result little. A full year also keeps seasonal lets (for example summer-only flats) from being marked inactive, and it matches Inside Airbnb's own "last twelve months" review columns.
  - **Resulting split:** about 56% active, 26% inactive, 18% no reviews.
  - **Reviews stand in for bookings.** Inside Airbnb has no booking data, and a listing can be booked without getting a review, so `inactive` means "no sign of activity", not "certainly not rented".

## Data notes and limitations

- **A format check is not a verification.** `registration number` means the value _looks_ like a Berlin registration number. It is not checked against the official register.
- **Edge case:** 4 listings (2 `legal entity`, 2 `private individual`) contain a registration-format number _inside_ template text. They are counted as not valid because the rule needs the whole value to be the number. That is too few to visibly move any district share.
- **Host counts were checked:** `calculated_host_listings_count` matches the number of rows per `host_id` for every host (0 mismatches), so it counts Berlin listings only and is safe to use for the size bands.
- **Review counts were checked:** the review count and last review date computed from the reviews file match Inside Airbnb's own `number_of_reviews` and `last_review` in the listings file for all 12,376 listings (0 mismatches). A singular test keeps checking this on every build.
- **Single snapshot:** all numbers come from the 2026-09-19 scrape, so this is a point-in-time picture, not a trend.
- **One scrape spans two days:** 2026-09-19 is the release label, but the scraper read listing pages over two days. 436 listings were scraped on 2026-09-19 and 11,940 on 2026-09-20 (`last_scraped`). So 14 reviews are dated 2026-09-20, one day after the label. They are valid: each was posted before its own listing page was scraped. Date checks compare each review with its own listing's `scraped_date`, not with the release date.

## How to run it

No database server or credentials needed, because DuckDB is a single local file. Tested on macOS (zsh) with Python 3.

```bash
git clone <this repo> && cd airbnb-berlin-dbt
python3 -m venv .venv && source .venv/bin/activate
python -m pip install -r requirements.txt
cp profiles.yml.example profiles.yml   # local dbt profile, gitignored

# 1. Download the source data
mkdir -p data/raw
D=https://data.insideairbnb.com/germany/be/berlin/2026-09-19
curl -L -o data/raw/listings.csv.gz    $D/data/listings.csv.gz
curl -L -o data/raw/reviews.csv.gz     $D/data/reviews.csv.gz
curl -L -o data/raw/neighbourhoods.csv $D/visualisations/neighbourhoods.csv

# 2. Load raw files into DuckDB (creates airbnb_berlin.duckdb, schema `raw`)
python scripts/load_raw.py

# 3. Build and test all models (run dbt from the repo root)
dbt debug
dbt build

# 4. Browse the documentation and lineage graph
dbt docs generate && dbt docs serve
```

## Project structure

```
scripts/load_raw.py              raw files -> DuckDB schema `raw` (all VARCHAR + metadata columns)
models/staging/airbnb/           source definitions + stg_listings, stg_reviews (views)
models/intermediate/             int_listing_activity: review activity per listing (view)
models/marts/                    business-facing aggregates (tables)
analyses/                        queries behind README findings (compile with dbt compile)
tests/                           custom singular tests
profiles.yml.example             DuckDB connection template (copy to profiles.yml)
requirements.txt                 pinned dbt-core, dbt-duckdb, duckdb
requirements-dev.txt             optional exploration tools (JupyterLab, pandas)
```

## Roadmap

- [x] Raw ingestion with load metadata
- [x] `stg_listings` with derived host size band and license type
- [x] `mart_host_concentration` with generic and singular tests
- [x] `mart_registration_coverage` with generic and singular tests
- [x] Stage `reviews` (`stg_reviews`) to add an activity signal (active vs. inactive listings)
- [x] CI with GitHub Actions: run `dbt build` on every pull request
- [ ] Load several snapshots to track coverage over time (incremental models or snapshots)
