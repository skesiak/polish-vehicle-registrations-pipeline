-- brand share in a region vs in Poland (index 1.0 = same as Poland)
-- used vehicles only, no Mazowieckie: new cars are skewed by leasing
WITH used AS (
    SELECT voivodeship_code, brand
    FROM stg_vehicles
    WHERE origin_category IN ('used_import', 'used_domestic')
      AND brand IS NOT NULL
      AND voivodeship_code <> '14'
),
top_brands AS (
    SELECT brand
    FROM used
    GROUP BY brand
    ORDER BY COUNT(*) DESC
    LIMIT 8
),
national AS (
    SELECT brand, COUNT(*) * 100.0 / (SELECT COUNT(*) FROM used) AS national_share_pct
    FROM used
    GROUP BY brand
),
regional AS (
    SELECT
        voivodeship_code,
        brand,
        COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY voivodeship_code) AS share_pct
    FROM used
    GROUP BY voivodeship_code, brand
)
SELECT
    v.voivodeship_name,
    r.brand,
    ROUND(r.share_pct, 1) AS share_pct,
    ROUND(n.national_share_pct, 1) AS national_share_pct,
    ROUND(r.share_pct / n.national_share_pct, 2) AS index_vs_country
FROM regional r
JOIN top_brands USING (brand)
JOIN national n USING (brand)
JOIN read_csv('data/reference/voivodeships.csv', types = {'voivodeship_code': 'VARCHAR'}) v
    USING (voivodeship_code)
ORDER BY r.brand, index_vs_country DESC;
