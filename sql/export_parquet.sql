-- snapshot of the cleaned table, published as a GitHub release asset
-- so the pipeline can be rebuilt without the long API download
COPY stg_vehicles TO 'data/release/stg_vehicles.parquet' (FORMAT parquet, COMPRESSION zstd);
