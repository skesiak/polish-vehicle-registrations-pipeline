-- flat files for the Tableau Public dashboard (it cannot read DuckDB or Parquet)
-- counts are pre-aggregated so the file stays small;
-- average age = SUM(age_sum) / SUM(age_count) in Tableau

CREATE OR REPLACE TEMP TABLE tableau_base AS
WITH top_brands AS (
    SELECT brand
    FROM stg_vehicles
    WHERE brand IS NOT NULL
    GROUP BY brand
    ORDER BY COUNT(*) DESC
    LIMIT 15
),
-- same rule as analysis/fleet_cities.sql
fleet_counties AS (
    SELECT voivodeship_code, county
    FROM stg_vehicles
    GROUP BY ALL
    HAVING COUNT(*) >= 20000
       AND COUNT(*) FILTER (WHERE origin_category IN ('new_domestic', 'new_import')) * 100.0 / COUNT(*) >= 65
),
voivodeships AS (
    SELECT
        voivodeship_code,
        upper(left(voivodeship_name, 1)) || substr(voivodeship_name, 2) AS voivodeship
    FROM read_csv('data/reference/voivodeships.csv', types = {'voivodeship_code': 'VARCHAR'})
)
SELECT
    strptime(s.period, '%Y%m')::DATE AS month,
    v.voivodeship,
    f.county IS NOT NULL AS fleet_county,
    CASE s.vehicle_type
        WHEN 'SAMOCHÓD OSOBOWY'   THEN 'car'
        WHEN 'SAMOCHÓD CIĘŻAROWY' THEN 'truck'
    END AS vehicle_type,
    CASE
        WHEN s.origin_category IN ('new_domestic', 'new_import')   THEN 'new'
        WHEN s.origin_category IN ('used_domestic', 'used_import') THEN 'used'
        ELSE 'other'
    END AS condition,
    s.origin_category AS origin,
    s.fuel_category AS fuel,
    -- same rule as analysis/chinese_brands_share.sql
    CASE
        WHEN s.brand IN ('MG', 'BYD', 'CHERY', 'GEELY', 'JAC', 'MAXUS', 'DONGFENG',
                         'DFSK', 'SKYWORTH', 'FOTON', 'SWM')
          OR (s.brand IS NULL AND (
                 s.model LIKE 'OMODA%' OR s.model LIKE 'JAECOO%'
              OR s.model LIKE 'BEIJING%' OR s.model = 'X55'
              OR s.model IN ('T03', 'C10', 'B10')
              OR s.model LIKE 'JETOUR%' OR s.model = 'DASHING'))
            THEN 'Chinese brands'
        WHEN s.brand IN (SELECT brand FROM top_brands) THEN s.brand
        ELSE 'Other'
    END AS brand_group,
    s.age_at_registration AS age
FROM stg_vehicles s
JOIN voivodeships v USING (voivodeship_code)
LEFT JOIN fleet_counties f USING (voivodeship_code, county);

COPY (
    SELECT
        month, voivodeship, fleet_county, vehicle_type, condition, origin, fuel, brand_group,
        COUNT(*) AS registrations,
        SUM(age) AS age_sum,
        COUNT(age) AS age_count
    FROM tableau_base
    GROUP BY ALL
    ORDER BY ALL
) TO 'data/tableau/registrations.csv' (HEADER);

-- ages above 30 are grouped so the histogram has no long empty tail
COPY (
    SELECT
        voivodeship, fleet_county, vehicle_type, condition,
        LEAST(age, 30) AS age,
        COUNT(*) AS registrations
    FROM tableau_base
    WHERE age IS NOT NULL
    GROUP BY ALL
    ORDER BY ALL
) TO 'data/tableau/age_distribution.csv' (HEADER);
