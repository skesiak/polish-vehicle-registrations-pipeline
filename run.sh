#!/usr/bin/env bash
set -euo pipefail

# Full rebuild of the database, tests and charts.
# Usage: ./run.sh
#
# Two ways to build, picked automatically:
# - raw JSON files in data/raw/        -> full build from the API download
# - only data/release/*.parquet        -> build from the published snapshot

DB="fleet.duckdb"
PARQUET="data/release/stg_vehicles.parquet"
RELEASE_URL="https://github.com/skesiak/polish-vehicle-registrations-pipeline/releases/latest/download/stg_vehicles.parquet"

run_tests() {
    local results
    results=$(duckdb "$DB" -csv -f "$1")
    echo "$results"
    if echo "$results" | grep -q FAIL; then
        echo ""
        echo "Data quality tests FAILED. Database left in place for inspection."
        exit 1
    fi
}

echo "=== 1/5 checking input data ==="

mkdir -p data/raw data/release
RAW_COUNT=$(find data/raw -maxdepth 1 -name '*.json' | wc -l | tr -d ' ')

if [ "$RAW_COUNT" -gt 0 ]; then
    MODE="raw"
    echo "Found $RAW_COUNT JSON files, building from raw data"
elif [ -f "$PARQUET" ]; then
    MODE="parquet"
    echo "No raw data, building from $PARQUET"
else
    echo "No input data found. Either:"
    echo "  download the snapshot:  curl -L -o $PARQUET $RELEASE_URL"
    echo "  or collect from the API (takes many hours):  python src/fetch_cepik.py"
    exit 1
fi

echo "=== 2/5 removing old database ==="

rm -f "$DB"

echo "=== 3/5 building tables ==="

if [ "$MODE" = "raw" ]; then
    duckdb "$DB" -f sql/load_raw.sql
    echo "  raw_vehicles done"
    duckdb "$DB" -f sql/stg_vehicles.sql
    echo "  stg_vehicles done"
else
    duckdb "$DB" -f sql/load_stg_from_parquet.sql
    echo "  stg_vehicles loaded from snapshot"
fi

duckdb "$DB" -f sql/fct_registrations_monthly.sql
echo "  fct_registrations_monthly done"

echo "=== 4/5 running data quality tests ==="

run_tests sql/tests.sql
if [ "$MODE" = "raw" ]; then
    run_tests sql/tests_raw.sql
fi
echo "All data quality tests passed."

if [ "$MODE" = "raw" ]; then
    duckdb "$DB" -f sql/export_parquet.sql
    echo "Snapshot saved to $PARQUET"
fi

echo "=== 5/5 making charts ==="

python src/make_charts.py
echo "Charts saved in charts/"

mkdir -p data/tableau
duckdb "$DB" -f sql/export_tableau.sql
echo "Tableau files saved in data/tableau/"

echo ""
echo "Done. Database: $DB"
