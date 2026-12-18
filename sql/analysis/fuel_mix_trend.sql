-- fuel shares by month, new and used separately (they move in opposite directions)
-- year-ago month matched by date: a missing month gives NULL, not a wrong comparison
WITH monthly AS (
    SELECT
        period,
        condition,
        CASE WHEN fuel_category IN ('petrol', 'diesel', 'hybrid_petrol', 'hybrid_diesel', 'electric')
             THEN fuel_category ELSE 'other' END AS fuel,
        SUM(registrations) AS registrations
    FROM fct_registrations_monthly
    WHERE condition IN ('new', 'used')
    GROUP BY ALL
),
shares AS (
    SELECT
        *,
        registrations * 100.0 / SUM(registrations) OVER (PARTITION BY period, condition) AS share_pct
    FROM monthly
)
SELECT
    cur.period,
    cur.condition,
    cur.fuel,
    cur.registrations,
    ROUND(cur.share_pct, 1) AS share_pct,
    ROUND(prev.share_pct, 1) AS share_pct_year_ago,
    ROUND(cur.share_pct - prev.share_pct, 1) AS change_pts_vs_year_ago
FROM shares cur
LEFT JOIN shares prev
    ON  prev.condition = cur.condition
    AND prev.fuel = cur.fuel
    AND prev.period = strftime(strptime(cur.period, '%Y%m') - INTERVAL 1 YEAR, '%Y%m')
ORDER BY cur.condition, cur.fuel, cur.period;
