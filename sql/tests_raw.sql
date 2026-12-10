-- tests that need the raw JSON files; skipped when building from the Parquet snapshot

-- API count on page 1 vs rows loaded; count = 201 is a placeholder, skipped
-- up to 1% missing allowed: vehicles leave the register during download
SELECT 'download_complete' AS test,
       CASE WHEN COUNT(*) FILTER (WHERE got < expected * 0.99) = 0
            THEN 'PASS' ELSE 'FAIL' END AS status
FROM (
    SELECT regexp_extract(filename, 'pojazdy_(\d{2}_\d{6})_', 1) AS region_month,
           meta.count::BIGINT AS expected
    FROM read_json_auto('data/raw/pojazdy_*_p0001.json', filename = true)
) e
JOIN (
    SELECT regexp_extract(source_file, 'pojazdy_(\d{2}_\d{6})_', 1) AS region_month,
           COUNT(*) AS got
    FROM raw_vehicles
    GROUP BY 1
) g USING (region_month)
WHERE expected <> 201;
