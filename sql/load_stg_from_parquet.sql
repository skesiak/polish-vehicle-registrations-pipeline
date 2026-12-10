-- used instead of load_raw.sql + stg_vehicles.sql when there are no raw files
DROP TABLE IF EXISTS stg_vehicles;

CREATE TABLE stg_vehicles AS
SELECT * FROM read_parquet('data/release/stg_vehicles.parquet');
