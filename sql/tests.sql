-- run.sh stops the build if any test fails
-- tests that need the raw JSON files are in tests_raw.sql

-- expected = regions x months in range, no hard-coded number
SELECT 'every_region_has_every_month' AS test,
       CASE WHEN (SELECT COUNT(*) FROM (SELECT DISTINCT voivodeship_code, period FROM stg_vehicles))
                 = (SELECT COUNT(*) FROM read_csv('data/reference/voivodeships.csv',
                                                  types = {'voivodeship_code': 'VARCHAR'}))
                   * (SELECT date_diff('month', strptime(MIN(period), '%Y%m'), strptime(MAX(period), '%Y%m')) + 1
                      FROM stg_vehicles)
            THEN 'PASS' ELSE 'FAIL' END AS status

UNION ALL

SELECT 'no_duplicate_vehicle_id',
       CASE WHEN COUNT(*) = COUNT(DISTINCT vehicle_id)
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles

UNION ALL

-- ANTI JOIN, so a NULL code fails too (NOT IN would let it pass)
SELECT 'all_voivodeship_codes_known',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles s
ANTI JOIN read_csv('data/reference/voivodeships.csv', types = {'voivodeship_code': 'VARCHAR'}) r
    USING (voivodeship_code)

UNION ALL

SELECT 'origin_category_values',
       CASE WHEN COUNT(*) FILTER (WHERE origin_category IS NULL OR origin_category NOT IN
                ('new_domestic', 'new_import', 'used_domestic', 'used_import', 'other')) = 0
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles

UNION ALL

SELECT 'fuel_category_values',
       CASE WHEN COUNT(*) FILTER (WHERE fuel_category IS NULL OR fuel_category NOT IN
                ('petrol', 'diesel', 'hybrid_petrol', 'hybrid_diesel', 'electric', 'lpg', 'other')) = 0
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles

UNION ALL

SELECT 'period_matches_registration_date',
       CASE WHEN COUNT(*) FILTER (WHERE period <> strftime(first_registration_date, '%Y%m')) = 0
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles

UNION ALL

-- max observed: 76 years (vintage vehicles are registered too), 100 leaves headroom
SELECT 'age_in_plausible_range',
       CASE WHEN COUNT(*) FILTER (WHERE age_at_registration < 0 OR age_at_registration > 100) = 0
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles

UNION ALL

SELECT 'age_null_share',
       CASE WHEN COUNT(*) FILTER (WHERE age_at_registration IS NULL) * 100.0 / COUNT(*) < 0.1
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles

UNION ALL

-- observed: 0.03-0.09% across all 24 periods
SELECT 'fuel_other_share',
       CASE WHEN COUNT(*) FILTER (WHERE fuel_category = 'other') * 100.0 / COUNT(*) < 0.5
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles

UNION ALL

-- used vehicles only: new brands (Cupra, Chinese) come with an empty brand
-- observed: 0.8%
SELECT 'brand_null_share_used',
       CASE WHEN COUNT(*) FILTER (WHERE brand IS NULL) * 100.0 / COUNT(*) < 2.0
            THEN 'PASS' ELSE 'FAIL' END
FROM stg_vehicles
WHERE origin_category IN ('used_domestic', 'used_import')

UNION ALL

SELECT 'fact_grain_unique',
       CASE WHEN COUNT(*) = COUNT(DISTINCT (period, voivodeship_code, county, fuel_category, condition))
            THEN 'PASS' ELSE 'FAIL' END
FROM fct_registrations_monthly

UNION ALL

SELECT 'fact_sum_matches_staging',
       CASE WHEN (SELECT SUM(registrations) FROM fct_registrations_monthly)
                 = (SELECT COUNT(*) FROM stg_vehicles)
            THEN 'PASS' ELSE 'FAIL' END;
