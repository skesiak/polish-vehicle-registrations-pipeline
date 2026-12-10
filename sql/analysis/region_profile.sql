-- left out: Mazowieckie and fleet counties (20k+ registrations, 65%+ new),
-- where leasing companies register cars at their head office
-- no median age: vehicles are either new or ~10 years old, so medians jump
WITH county_stats AS (
    SELECT
        voivodeship_code,
        county,
        COUNT(*) AS registrations,
        COUNT(*) FILTER (WHERE origin_category IN ('new_domestic', 'new_import')) * 100.0 / COUNT(*) AS new_share_pct
    FROM stg_vehicles
    GROUP BY ALL
),
fleet_counties AS (
    SELECT voivodeship_code, county
    FROM county_stats
    WHERE registrations >= 20000 AND new_share_pct >= 65
),
vehicles AS (
    SELECT s.*
    FROM stg_vehicles s
    ANTI JOIN fleet_counties f USING (voivodeship_code, county)
    WHERE s.voivodeship_code <> '14'
)
SELECT
    r.voivodeship_name,
    COUNT(*) AS registrations,
    ROUND(COUNT(*) FILTER (WHERE origin_category IN ('new_domestic', 'new_import')) * 100.0 / COUNT(*), 1) AS new_share_pct,
    ROUND(COUNT(*) FILTER (WHERE origin_category = 'used_import') * 100.0 / COUNT(*), 1) AS used_import_share_pct,
    ROUND(AVG(age_at_registration) FILTER (WHERE origin_category = 'used_import'), 1) AS used_import_avg_age,
    RANK() OVER (ORDER BY COUNT(*) FILTER (WHERE origin_category IN ('new_domestic', 'new_import')) * 1.0 / COUNT(*)) AS rank_fewest_new
FROM vehicles v
JOIN read_csv('data/reference/voivodeships.csv', types = {'voivodeship_code': 'VARCHAR'}) r
    USING (voivodeship_code)
GROUP BY r.voivodeship_name
ORDER BY new_share_pct;
