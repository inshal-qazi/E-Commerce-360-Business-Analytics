-- =============================================================================
-- MetricRise E-Commerce Analytics | 10_target_analysis.sql
-- Purpose : Compare actual delivered revenue and gross profit against business
--           targets at the exact grain of (month x market x category).
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales).
--
-- IMPORTANT GRAIN NOTE:
--   fact_targets is stored at (month_date_key x market_id x category_id).
--   Sales MUST be aggregated to that exact grain BEFORE joining to prevent
--   multiplying revenue_target_usd and gross_profit_target_usd.
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Overall Actual vs. Target summary (2023-2025)
-- -----------------------------------------------------------------------------
WITH actual_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        p.category_id,
        SUM(s.net_revenue_usd) AS actual_revenue_usd,
        SUM(s.gross_profit_usd) AS actual_gross_profit_usd
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        p.category_id
),
variance_base AS (
    SELECT
        t.month_date_key,
        t.market_id,
        t.category_id,
        t.revenue_target_usd,
        t.gross_profit_target_usd,
        COALESCE(a.actual_revenue_usd, 0) AS actual_revenue_usd,
        COALESCE(a.actual_gross_profit_usd, 0) AS actual_gross_profit_usd
    FROM fact_targets t
    LEFT JOIN actual_agg a
        ON t.month_date_key = a.month_date_key
       AND t.market_id = a.market_id
       AND t.category_id = a.category_id
)
SELECT
    ROUND(SUM(actual_revenue_usd), 2) AS actual_revenue_usd,
    ROUND(SUM(revenue_target_usd), 2) AS target_revenue_usd,
    ROUND(SUM(actual_revenue_usd) - SUM(revenue_target_usd), 2) AS revenue_variance_usd,
    ROUND(100.0 * SUM(actual_revenue_usd) / NULLIF(SUM(revenue_target_usd), 0), 2) AS revenue_achievement_pct,
    ROUND(SUM(actual_gross_profit_usd), 2) AS actual_gross_profit_usd,
    ROUND(SUM(gross_profit_target_usd), 2) AS target_gross_profit_usd,
    ROUND(SUM(actual_gross_profit_usd) - SUM(gross_profit_target_usd), 2) AS gross_profit_variance_usd,
    ROUND(100.0 * SUM(actual_gross_profit_usd) / NULLIF(SUM(gross_profit_target_usd), 0), 2) AS gross_profit_achievement_pct
FROM variance_base;

-- -----------------------------------------------------------------------------
-- 2. Yearly Actual vs. Target comparison
-- -----------------------------------------------------------------------------
WITH actual_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        p.category_id,
        SUM(s.net_revenue_usd) AS actual_revenue_usd,
        SUM(s.gross_profit_usd) AS actual_gross_profit_usd
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        p.category_id
)
SELECT
    d.calendar_year,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)), 2) AS actual_revenue_usd,
    ROUND(SUM(t.revenue_target_usd), 2) AS target_revenue_usd,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)) - SUM(t.revenue_target_usd), 2) AS revenue_variance_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_revenue_usd, 0)) / NULLIF(SUM(t.revenue_target_usd), 0), 2) AS revenue_achievement_pct,
    ROUND(SUM(COALESCE(a.actual_gross_profit_usd, 0)), 2) AS actual_gross_profit_usd,
    ROUND(SUM(t.gross_profit_target_usd), 2) AS target_gross_profit_usd,
    ROUND(SUM(COALESCE(a.actual_gross_profit_usd, 0)) - SUM(t.gross_profit_target_usd), 2) AS gp_variance_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_gross_profit_usd, 0)) / NULLIF(SUM(t.gross_profit_target_usd), 0), 2) AS gp_achievement_pct
FROM fact_targets t
INNER JOIN dim_date d
    ON t.month_date_key = d.date_key
LEFT JOIN actual_agg a
    ON t.month_date_key = a.month_date_key
   AND t.market_id = a.market_id
   AND t.category_id = a.category_id
GROUP BY d.calendar_year
ORDER BY d.calendar_year;

-- -----------------------------------------------------------------------------
-- 3. Monthly performance variance (all 36 months)
-- -----------------------------------------------------------------------------
WITH actual_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        p.category_id,
        SUM(s.net_revenue_usd) AS actual_revenue_usd,
        SUM(s.gross_profit_usd) AS actual_gross_profit_usd
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        p.category_id
)
SELECT
    d.year_month_label,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)), 2) AS actual_revenue_usd,
    ROUND(SUM(t.revenue_target_usd), 2) AS target_revenue_usd,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)) - SUM(t.revenue_target_usd), 2) AS revenue_variance_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_revenue_usd, 0)) / NULLIF(SUM(t.revenue_target_usd), 0), 2) AS revenue_achievement_pct,
    ROUND(SUM(COALESCE(a.actual_gross_profit_usd, 0)), 2) AS actual_gross_profit_usd,
    ROUND(SUM(t.gross_profit_target_usd), 2) AS target_gross_profit_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_gross_profit_usd, 0)) / NULLIF(SUM(t.gross_profit_target_usd), 0), 2) AS gp_achievement_pct,
    CASE
        WHEN SUM(COALESCE(a.actual_revenue_usd, 0)) >= SUM(t.revenue_target_usd) THEN 'Target Met'
        ELSE 'Below Target'
    END AS monthly_status
FROM fact_targets t
INNER JOIN dim_date d
    ON t.month_date_key = d.date_key
LEFT JOIN actual_agg a
    ON t.month_date_key = a.month_date_key
   AND t.market_id = a.market_id
   AND t.category_id = a.category_id
GROUP BY d.year_month_label
ORDER BY d.year_month_label;

-- -----------------------------------------------------------------------------
-- 4. Market-level target achievement (identifies underperforming markets)
-- -----------------------------------------------------------------------------
WITH actual_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        p.category_id,
        SUM(s.net_revenue_usd) AS actual_revenue_usd,
        SUM(s.gross_profit_usd) AS actual_gross_profit_usd
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        p.category_id
)
SELECT
    m.region_name,
    m.country,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)), 2) AS actual_revenue_usd,
    ROUND(SUM(t.revenue_target_usd), 2) AS target_revenue_usd,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)) - SUM(t.revenue_target_usd), 2) AS revenue_variance_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_revenue_usd, 0)) / NULLIF(SUM(t.revenue_target_usd), 0), 2) AS revenue_achievement_pct,
    ROUND(SUM(COALESCE(a.actual_gross_profit_usd, 0)), 2) AS actual_gross_profit_usd,
    ROUND(SUM(t.gross_profit_target_usd), 2) AS target_gross_profit_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_gross_profit_usd, 0)) / NULLIF(SUM(t.gross_profit_target_usd), 0), 2) AS gp_achievement_pct
FROM fact_targets t
INNER JOIN dim_market m
    ON t.market_id = m.market_id
LEFT JOIN actual_agg a
    ON t.month_date_key = a.month_date_key
   AND t.market_id = a.market_id
   AND t.category_id = a.category_id
GROUP BY m.region_name, m.country
ORDER BY revenue_achievement_pct ASC;

-- -----------------------------------------------------------------------------
-- 5. Category-level target achievement (identifies underperforming categories)
-- -----------------------------------------------------------------------------
WITH actual_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        p.category_id,
        SUM(s.net_revenue_usd) AS actual_revenue_usd,
        SUM(s.gross_profit_usd) AS actual_gross_profit_usd
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        p.category_id
)
SELECT
    c.category_name,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)), 2) AS actual_revenue_usd,
    ROUND(SUM(t.revenue_target_usd), 2) AS target_revenue_usd,
    ROUND(SUM(COALESCE(a.actual_revenue_usd, 0)) - SUM(t.revenue_target_usd), 2) AS revenue_variance_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_revenue_usd, 0)) / NULLIF(SUM(t.revenue_target_usd), 0), 2) AS revenue_achievement_pct,
    ROUND(SUM(COALESCE(a.actual_gross_profit_usd, 0)), 2) AS actual_gross_profit_usd,
    ROUND(SUM(t.gross_profit_target_usd), 2) AS target_gross_profit_usd,
    ROUND(100.0 * SUM(COALESCE(a.actual_gross_profit_usd, 0)) / NULLIF(SUM(t.gross_profit_target_usd), 0), 2) AS gp_achievement_pct
FROM fact_targets t
INNER JOIN dim_category c
    ON t.category_id = c.category_id
LEFT JOIN actual_agg a
    ON t.month_date_key = a.month_date_key
   AND t.market_id = a.market_id
   AND t.category_id = a.category_id
GROUP BY c.category_name
ORDER BY revenue_achievement_pct ASC;

-- -----------------------------------------------------------------------------
-- 6. Bottom 15 Market x Category x Month target misses (deep-dive triage)
-- -----------------------------------------------------------------------------
WITH actual_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        p.category_id,
        SUM(s.net_revenue_usd) AS actual_revenue_usd,
        SUM(s.gross_profit_usd) AS actual_gross_profit_usd
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        p.category_id
)
SELECT
    d.year_month_label,
    m.country,
    c.category_name,
    ROUND(COALESCE(a.actual_revenue_usd, 0), 2) AS actual_revenue_usd,
    ROUND(t.revenue_target_usd, 2) AS target_revenue_usd,
    ROUND(COALESCE(a.actual_revenue_usd, 0) - t.revenue_target_usd, 2) AS revenue_variance_usd,
    ROUND(100.0 * COALESCE(a.actual_revenue_usd, 0) / NULLIF(t.revenue_target_usd, 0), 2) AS revenue_achievement_pct
FROM fact_targets t
INNER JOIN dim_date d
    ON t.month_date_key = d.date_key
INNER JOIN dim_market m
    ON t.market_id = m.market_id
INNER JOIN dim_category c
    ON t.category_id = c.category_id
LEFT JOIN actual_agg a
    ON t.month_date_key = a.month_date_key
   AND t.market_id = a.market_id
   AND t.category_id = a.category_id
ORDER BY revenue_variance_usd ASC
LIMIT 15;
