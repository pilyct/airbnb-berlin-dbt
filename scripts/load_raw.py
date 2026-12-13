"""Load the Inside Airbnb Berlin files into the `raw` schema of a DuckDB file.

Run from the repo root:  python scripts/load_raw.py
Expected layout: one folder per scrape, named after its date in the
download URL, for example data/raw/2026-09-19/listings.csv.gz.
Every folder is loaded; each raw table holds all scrapes stacked together.
Every source column is loaded as VARCHAR (raw = exactly what the file said).
Three metadata columns are added: _source_file, _scrape_date (taken from the
folder name) and _loaded_at. Tables are rebuilt from scratch on every run.
"""
import argparse
import datetime
from pathlib import Path

import duckdb

TABLES = {
    "listings": "listings.csv.gz",
    "reviews": "reviews.csv.gz",
    "neighbourhoods": "neighbourhoods.csv",
}


def find_scrape_folders(raw_dir: Path) -> list[Path]:
    """Return the date folders in raw_dir, checking each name and its files."""
    if not raw_dir.is_dir():
        raise SystemExit(f"Folder not found: {raw_dir}")

    folders = sorted(p for p in raw_dir.iterdir() if p.is_dir())
    if not folders:
        raise SystemExit(f"No scrape folders in {raw_dir}. Expected e.g. {raw_dir}/2026-09-19/")

    problems = []
    for folder in folders:
        try:
            datetime.date.fromisoformat(folder.name)
        except ValueError:
            problems.append(f"{folder.name}: folder name is not a date (YYYY-MM-DD)")
            continue
        missing = [f for f in TABLES.values() if not (folder / f).exists()]
        if missing:
            problems.append(f"{folder.name}: missing {', '.join(missing)}")
    if problems:
        raise SystemExit("Cannot load:\n  " + "\n  ".join(problems))

    return folders


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--db", default="airbnb_berlin.duckdb", help="DuckDB file to write")
    parser.add_argument("--raw-dir", default="data/raw", help="folder with one subfolder per scrape date")
    args = parser.parse_args()

    raw_dir = Path(args.raw_dir)
    folders = find_scrape_folders(raw_dir)
    print(f"Scrapes found: {', '.join(f.name for f in folders)}")

    con = duckdb.connect(args.db)
    con.execute("create schema if not exists raw")

    for table, filename in TABLES.items():
        # union_by_name: match columns by name, so scrapes whose columns
        # differ slightly still stack (missing columns become null).
        con.execute(
            f"""
            create or replace table raw.{table} as
            select
                * exclude (filename),
                filename as _source_file,
                regexp_extract(filename, '(\\d{{4}}-\\d{{2}}-\\d{{2}})', 1)::date as _scrape_date,
                current_timestamp as _loaded_at
            from read_csv(?, all_varchar = true, filename = true, union_by_name = true)
            """,
            [str(raw_dir / "*" / filename)],
        )
        counts = con.execute(
            f"select _scrape_date, count(*) from raw.{table} group by 1 order by 1"
        ).fetchall()
        per_scrape = ", ".join(f"{d}: {n:,}" for d, n in counts)
        print(f"raw.{table}: {per_scrape}")

    con.close()


if __name__ == "__main__":
    main()
