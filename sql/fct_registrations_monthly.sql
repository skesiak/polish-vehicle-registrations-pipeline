DROP TABLE IF EXISTS fct_registrations_monthly;

-- counts only, so rows add up to any level (region, country)
-- medians and averages are computed from stg_vehicles when needed
CREATE TABLE fct_registrations_monthly AS
SELECT
    period,
    voivodeship_code,
    county,
    fuel_category,
    CASE
        WHEN origin_category IN ('new_domestic', 'new_import')   THEN 'new'
        WHEN origin_category IN ('used_domestic', 'used_import') THEN 'used'
        ELSE 'other'
    END AS condition,
    COUNT(*) AS registrations,
    COUNT(*) FILTER (WHERE origin_category = 'new_domestic')  AS new_domestic_count,
    COUNT(*) FILTER (WHERE origin_category = 'new_import')    AS new_import_count,
    COUNT(*) FILTER (WHERE origin_category = 'used_domestic') AS used_domestic_count,
    COUNT(*) FILTER (WHERE origin_category = 'used_import')   AS used_import_count
FROM stg_vehicles
GROUP BY ALL;
