-- lower bound: newer Chinese brands have an empty brand field,
-- so they are matched by model name
WITH new_cars AS (
    SELECT
        period,
        brand IN ('MG', 'BYD', 'CHERY', 'GEELY', 'JAC', 'MAXUS', 'DONGFENG',
                  'DFSK', 'SKYWORTH', 'FOTON', 'SWM')
        OR (
            brand IS NULL
            AND (
                model LIKE 'OMODA%'                          -- Omoda
                OR model LIKE 'JAECOO%'                      -- Jaecoo
                OR model LIKE 'BEIJING%' OR model = 'X55'    -- BAIC
                OR model IN ('T03', 'C10', 'B10')            -- Leapmotor
                OR model LIKE 'JETOUR%' OR model = 'DASHING' -- Jetour
            )
        ) AS is_chinese
    FROM stg_vehicles
    WHERE origin_category IN ('new_domestic', 'new_import')
)
SELECT
    period,
    COUNT(*) AS new_cars,
    COUNT(*) FILTER (WHERE is_chinese) AS chinese_cars,
    ROUND(COUNT(*) FILTER (WHERE is_chinese) * 100.0 / COUNT(*), 1) AS chinese_share_pct
FROM new_cars
GROUP BY period
ORDER BY period;
