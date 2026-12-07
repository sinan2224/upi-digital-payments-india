-- PhonePe Pulse Digital Payments Analysis (DuckDB SQL)
-- Note: All figures reflect PhonePe platform activity only (not industry-wide UPI).

-- [q1_national_growth]
-- 1. National quarterly transaction count, amount, and year-over-year (YoY) growth
WITH national_quarterly AS (
    SELECT
        year,
        quarter,
        CONCAT(CAST(year AS VARCHAR), '-Q', CAST(quarter AS VARCHAR)) AS period,
        SUM(count) AS total_count,
        ROUND(SUM(amount), 2) AS total_amount
    FROM 'data/processed/state_transactions.parquet'
    GROUP BY year, quarter
)
SELECT
    year,
    quarter,
    period,
    total_count,
    total_amount,
    LAG(total_count, 4) OVER (ORDER BY year, quarter) AS prev_year_count,
    LAG(total_amount, 4) OVER (ORDER BY year, quarter) AS prev_year_amount,
    ROUND(
        (total_count - LAG(total_count, 4) OVER (ORDER BY year, quarter)) * 100.0
        / NULLIF(LAG(total_count, 4) OVER (ORDER BY year, quarter), 0),
        2
    ) AS yoy_count_growth_pct,
    ROUND(
        (total_amount - LAG(total_amount, 4) OVER (ORDER BY year, quarter)) * 100.0
        / NULLIF(LAG(total_amount, 4) OVER (ORDER BY year, quarter), 0),
        2
    ) AS yoy_amount_growth_pct
FROM national_quarterly
ORDER BY year, quarter;


-- [q2_avg_transaction_value]
-- 2. Average transaction value (amount / count in INR) over time
WITH national_atv AS (
    SELECT
        year,
        quarter,
        CONCAT(CAST(year AS VARCHAR), '-Q', CAST(quarter AS VARCHAR)) AS period,
        SUM(count) AS total_count,
        ROUND(SUM(amount), 2) AS total_amount,
        ROUND(SUM(amount) / NULLIF(SUM(count), 0), 2) AS avg_tx_value_inr
    FROM 'data/processed/state_transactions.parquet'
    GROUP BY year, quarter
)
SELECT
    year,
    quarter,
    period,
    total_count,
    total_amount,
    avg_tx_value_inr,
    LAG(avg_tx_value_inr, 4) OVER (ORDER BY year, quarter) AS prev_year_atv_inr,
    ROUND(
        (avg_tx_value_inr - LAG(avg_tx_value_inr, 4) OVER (ORDER BY year, quarter)) * 100.0
        / NULLIF(LAG(avg_tx_value_inr, 4) OVER (ORDER BY year, quarter), 0),
        2
    ) AS yoy_atv_change_pct
FROM national_atv
ORDER BY year, quarter;


-- [q3_category_mix_quarterly]
-- 3a. Quarterly payment category counts and percentage share over time
WITH quarter_totals AS (
    SELECT
        year,
        quarter,
        SUM(count) AS quarter_total_count
    FROM 'data/processed/national_transactions_category.parquet'
    GROUP BY year, quarter
),
first_year_share AS (
    SELECT
        category,
        ROUND(SUM(count) * 100.0 / SUM(SUM(count)) OVER (), 2) AS share_2018_pct
    FROM 'data/processed/national_transactions_category.parquet'
    WHERE year = 2018
    GROUP BY category
)
SELECT
    c.year,
    c.quarter,
    CONCAT(CAST(c.year AS VARCHAR), '-Q', CAST(c.quarter AS VARCHAR)) AS period,
    c.category,
    c.count,
    t.quarter_total_count,
    ROUND(c.count * 100.0 / NULLIF(t.quarter_total_count, 0), 2) AS share_pct,
    f.share_2018_pct,
    ROUND((c.count * 100.0 / NULLIF(t.quarter_total_count, 0)) - f.share_2018_pct, 2) AS share_change_vs_2018_pp
FROM 'data/processed/national_transactions_category.parquet' c
JOIN quarter_totals t
    ON c.year = t.year AND c.quarter = t.quarter
JOIN first_year_share f
    ON c.category = f.category
ORDER BY c.year, c.quarter, c.category;


-- [q3_category_growth_summary]
-- 3b. Payment category growth: 2018 Q1-Q3 vs 2026 Q1-Q3 (apples-to-apples 9-month comparison)
WITH y2018 AS (
    SELECT
        category,
        SUM(count) AS count_2018_9m,
        ROUND(SUM(count) * 100.0 / SUM(SUM(count)) OVER (), 2) AS share_2018_pct
    FROM 'data/processed/national_transactions_category.parquet'
    WHERE year = 2018 AND quarter IN (1, 2, 3)
    GROUP BY category
),
y2026 AS (
    SELECT
        category,
        SUM(count) AS count_2026_9m,
        ROUND(SUM(count) * 100.0 / SUM(SUM(count)) OVER (), 2) AS share_2026_pct
    FROM 'data/processed/national_transactions_category.parquet'
    WHERE year = 2026 AND quarter IN (1, 2, 3)
    GROUP BY category
)
SELECT
    y2026.category,
    y2018.count_2018_9m,
    y2026.count_2026_9m,
    ROUND(y2026.count_2026_9m * 1.0 / NULLIF(y2018.count_2018_9m, 0), 1) AS growth_multiple_vs_2018,
    ROUND((y2026.count_2026_9m - y2018.count_2018_9m) * 100.0 / NULLIF(y2018.count_2018_9m, 0), 1) AS growth_pct_vs_2018,
    y2018.share_2018_pct,
    y2026.share_2026_pct,
    ROUND(y2026.share_2026_pct - y2018.share_2018_pct, 2) AS mix_shift_pp
FROM y2026
JOIN y2018
    ON y2026.category = y2018.category
ORDER BY growth_multiple_vs_2018 DESC;


-- [q4_state_rankings]
-- 4. State performance in latest quarter (2026 Q3): transactions per registered user & avg transaction value
WITH latest_states AS (
    SELECT
        t.state,
        t.year,
        t.quarter,
        t.count,
        ROUND(t.amount, 2) AS amount,
        u.registered_users,
        ROUND(t.count * 1.0 / NULLIF(u.registered_users, 0), 2) AS tx_per_user,
        ROUND(t.amount / NULLIF(t.count, 0), 2) AS avg_tx_value_inr
    FROM 'data/processed/state_transactions.parquet' t
    JOIN 'data/processed/state_users.parquet' u
        ON t.state = u.state AND t.year = u.year AND t.quarter = u.quarter
    WHERE t.year = 2026 AND t.quarter = 3
)
SELECT
    state,
    year,
    quarter,
    count,
    amount,
    registered_users,
    tx_per_user,
    avg_tx_value_inr,
    RANK() OVER (ORDER BY tx_per_user DESC) AS rank_tx_per_user,
    RANK() OVER (ORDER BY avg_tx_value_inr DESC) AS rank_avg_tx_value
FROM latest_states
ORDER BY tx_per_user DESC;


-- [q5_fastest_growing_districts]
-- 5. Fastest-growing districts over the last 2 years (2024 Q3 vs 2026 Q3)
-- Minimum size filter: at least 5,000,000 transactions in 2024 Q3 (~25th percentile)
SELECT
    d26.state,
    d26.district,
    d24.count AS count_2024_q3,
    d26.count AS count_2026_q3,
    ROUND(d24.amount, 2) AS amount_2024_q3,
    ROUND(d26.amount, 2) AS amount_2026_q3,
    ROUND((d26.count - d24.count) * 100.0 / NULLIF(d24.count, 0), 2) AS count_growth_2y_pct,
    ROUND((d26.amount - d24.amount) * 100.0 / NULLIF(d24.amount, 0), 2) AS amount_growth_2y_pct
FROM 'data/processed/district_transactions.parquet' d26
JOIN 'data/processed/district_transactions.parquet' d24
    ON d26.state = d24.state AND d26.district = d24.district
WHERE d26.year = 2026 AND d26.quarter = 3
  AND d24.year = 2024 AND d24.quarter = 3
  AND d24.count >= 5000000
ORDER BY count_growth_2y_pct DESC;


-- [q6_kerala_vs_national]
-- 6. Kerala districts vs national average on 2-year growth (2024 Q3->2026 Q3), YoY growth, and tx per user (2026 Q3)
WITH national_bench AS (
    SELECT
        SUM(CASE WHEN t.year = 2024 AND t.quarter = 3 THEN t.count ELSE 0 END) AS nat_24q3,
        SUM(CASE WHEN t.year = 2025 AND t.quarter = 3 THEN t.count ELSE 0 END) AS nat_25q3,
        SUM(CASE WHEN t.year = 2026 AND t.quarter = 3 THEN t.count ELSE 0 END) AS nat_26q3,
        (SELECT registered_users FROM 'data/processed/national_users.parquet' WHERE year = 2026 AND quarter = 3) AS nat_users_26q3
    FROM 'data/processed/state_transactions.parquet' t
),
national_metrics AS (
    SELECT
        ROUND((nat_26q3 - nat_24q3) * 100.0 / NULLIF(nat_24q3, 0), 2) AS national_growth_2y_pct,
        ROUND((nat_26q3 - nat_25q3) * 100.0 / NULLIF(nat_25q3, 0), 2) AS national_yoy_growth_pct,
        ROUND(nat_26q3 * 1.0 / NULLIF(nat_users_26q3, 0), 2) AS national_tx_per_user
    FROM national_bench
),
kerala_districts AS (
    SELECT
        d26.district,
        d24.count AS count_2024_q3,
        d25.count AS count_2025_q3,
        d26.count AS count_2026_q3,
        ROUND(d26.amount, 2) AS amount_2026_q3,
        u26.registered_users AS registered_users_2026_q3,
        ROUND((d26.count - d24.count) * 100.0 / NULLIF(d24.count, 0), 2) AS growth_2y_pct,
        ROUND((d26.count - d25.count) * 100.0 / NULLIF(d25.count, 0), 2) AS yoy_growth_pct,
        ROUND(d26.count * 1.0 / NULLIF(u26.registered_users, 0), 2) AS tx_per_user,
        ROUND(d26.amount / NULLIF(d26.count, 0), 2) AS avg_tx_value_inr
    FROM 'data/processed/district_transactions.parquet' d26
    JOIN 'data/processed/district_transactions.parquet' d24
        ON d26.state = d24.state AND d26.district = d24.district
    JOIN 'data/processed/district_transactions.parquet' d25
        ON d26.state = d25.state AND d26.district = d25.district
    JOIN 'data/processed/district_users.parquet' u26
        ON d26.state = u26.state AND d26.district = u26.district
        AND d26.year = u26.year AND d26.quarter = u26.quarter
    WHERE d26.state = 'Kerala'
      AND d26.year = 2026 AND d26.quarter = 3
      AND d24.year = 2024 AND d24.quarter = 3
      AND d25.year = 2025 AND d25.quarter = 3
)
SELECT
    k.*,
    n.national_growth_2y_pct,
    n.national_yoy_growth_pct,
    n.national_tx_per_user,
    ROUND(k.growth_2y_pct - n.national_growth_2y_pct, 2) AS diff_vs_nat_growth_2y_pp,
    ROUND(k.tx_per_user - n.national_tx_per_user, 2) AS diff_vs_nat_tx_per_user
FROM kerala_districts k
CROSS JOIN national_metrics n
ORDER BY k.tx_per_user DESC;
