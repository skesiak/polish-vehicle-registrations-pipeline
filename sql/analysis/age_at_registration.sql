SELECT
    LEAST(age_at_registration, 25) AS age,
    CASE
        WHEN origin_category IN ('new_domestic', 'new_import') THEN 'new'
        WHEN origin_category = 'used_import' THEN 'used_import'
        WHEN origin_category = 'used_domestic' THEN 'used_domestic'
        ELSE 'other'
    END AS origin,
    COUNT(*) AS registrations
FROM stg_vehicles
WHERE age_at_registration IS NOT NULL
GROUP BY ALL
ORDER BY age, origin;
