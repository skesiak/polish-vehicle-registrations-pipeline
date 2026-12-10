-- counties where new cars dominate: company and leasing registrations
WITH county_stats AS (
    SELECT
        voivodeship_code,
        county,
        COUNT(*) AS registrations,
        COUNT(*) FILTER (WHERE origin_category IN ('new_domestic', 'new_import')) * 100.0 / COUNT(*) AS new_share_pct
    FROM stg_vehicles
    GROUP BY ALL
),
region_totals AS (
    SELECT voivodeship_code, SUM(registrations) AS region_registrations
    FROM county_stats
    GROUP BY voivodeship_code
)
SELECT
    c.voivodeship_code,
    c.county,
    c.registrations,
    ROUND(c.new_share_pct, 1) AS new_share_pct,
    ROUND(c.registrations * 100.0 / r.region_registrations, 1) AS share_of_region_pct
FROM county_stats c
JOIN region_totals r USING (voivodeship_code)
WHERE c.registrations >= 20000
  AND c.new_share_pct >= 65
ORDER BY c.new_share_pct DESC;

-- Pomorskie and Śląskie with and without their fleet cities
SELECT
    voivodeship_code,
    ROUND(COUNT(*) FILTER (WHERE origin_category IN ('new_domestic', 'new_import')) * 100.0
          / COUNT(*), 1) AS new_share_pct_all,
    ROUND(COUNT(*) FILTER (WHERE origin_category IN ('new_domestic', 'new_import')
                             AND county NOT IN ('GDAŃSK', 'GDYNIA', 'KATOWICE')) * 100.0
          / COUNT(*) FILTER (WHERE county NOT IN ('GDAŃSK', 'GDYNIA', 'KATOWICE')), 1) AS new_share_pct_without_cities
FROM stg_vehicles
WHERE voivodeship_code IN ('22', '24')
GROUP BY voivodeship_code
ORDER BY voivodeship_code;
