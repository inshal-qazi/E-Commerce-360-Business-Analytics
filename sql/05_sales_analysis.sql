-- =============================================================================
-- MetricRise E-Commerce Analytics | 05_sales_analysis.sql
-- Purpose : Analyze sales growth (MoM, YoY), running totals, seasonality,
--           discount impact on profitability, market performance, revenue
--           concentration, and yearly profitability comparison.
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales).
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Monthly sales growth (MoM) and running revenue totals (overall & YTD)
--    Uses LAG() for month-over-month comparisons and SUM() OVER for cumulative.
-- -----------------------------------------------------------------------------
WITH monthly_sales AS (
    SELECT
        order_year,
        MONTH(order_month_start) AS month_num,
        order_year_month,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(quantity) AS units_sold,
        ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(gross_profit_usd), 2) AS gross_profit_usd
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY order_year, MONTH(order_month_start), order_year_month
)
SELECT
    order_year_month,
    total_orders,
    units_sold,
    net_revenue_usd,
    gross_profit_usd,
    LAG(net_revenue_usd) OVER (ORDER BY order_year_month) AS prev_month_revenue_usd,
    ROUND(
        100.0 * (net_revenue_usd - LAG(net_revenue_usd) OVER (ORDER BY order_year_month))
        / NULLIF(LAG(net_revenue_usd) OVER (ORDER BY order_year_month), 0),
        2
    ) AS mom_revenue_growth_pct,
    ROUND(SUM(net_revenue_usd) OVER (PARTITION BY order_year ORDER BY month_num), 2) AS ytd_running_revenue_usd,
    ROUND(SUM(net_revenue_usd) OVER (ORDER BY order_year_month), 2) AS cumulative_running_revenue_usd
FROM monthly_sales
ORDER BY order_year_month;

-- -----------------------------------------------------------------------------
-- 2. Year-over-year (YoY) monthly growth comparison
--    Matches the same calendar month across consecutive years via LAG(12).
-- -----------------------------------------------------------------------------
WITH monthly_sales AS (
    SELECT
        order_year,
        MONTH(order_month_start) AS month_num,
        order_year_month,
        ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(gross_profit_usd), 2) AS gross_profit_usd,
        COUNT(DISTINCT order_id) AS total_orders
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY order_year, MONTH(order_month_start), order_year_month
)
SELECT
    order_year_month,
    net_revenue_usd,
    LAG(net_revenue_usd, 12) OVER (ORDER BY order_year_month) AS prior_year_revenue_usd,
    ROUND(
        100.0 * (net_revenue_usd - LAG(net_revenue_usd, 12) OVER (ORDER BY order_year_month))
        / NULLIF(LAG(net_revenue_usd, 12) OVER (ORDER BY order_year_month), 0),
        2
    ) AS yoy_revenue_growth_pct,
    gross_profit_usd,
    ROUND(
        100.0 * (gross_profit_usd - LAG(gross_profit_usd, 12) OVER (ORDER BY order_year_month))
        / NULLIF(LAG(gross_profit_usd, 12) OVER (ORDER BY order_year_month), 0),
        2
    ) AS yoy_profit_growth_pct,
    total_orders
FROM monthly_sales
ORDER BY order_year_month;

-- -----------------------------------------------------------------------------
-- 3. Seasonal performance by calendar month (aggregated across 2023-2025)
--    Computes a seasonality index: month's avg revenue / overall monthly avg.
--    Index > 100 indicates above-average seasonal demand.
-- -----------------------------------------------------------------------------
WITH monthly_totals AS (
    SELECT
        order_year,
        MONTH(order_month_start) AS month_num,
        DATE_FORMAT(order_month_start, '%M') AS month_name,
        ROUND(SUM(net_revenue_usd), 2) AS month_revenue_usd,
        ROUND(SUM(gross_profit_usd), 2) AS month_profit_usd,
        COUNT(DISTINCT order_id) AS month_orders
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY order_year, MONTH(order_month_start), DATE_FORMAT(order_month_start, '%M')
),
month_seasonality AS (
    SELECT
        month_num,
        month_name,
        ROUND(AVG(month_revenue_usd), 2) AS avg_monthly_revenue_usd,
        ROUND(AVG(month_profit_usd), 2) AS avg_monthly_profit_usd,
        ROUND(AVG(month_orders), 0) AS avg_monthly_orders,
        ROUND(SUM(month_revenue_usd), 2) AS total_3yr_revenue_usd
    FROM monthly_totals
    GROUP BY month_num, month_name
)
SELECT
    month_num,
    month_name,
    avg_monthly_orders,
    avg_monthly_revenue_usd,
    avg_monthly_profit_usd,
    total_3yr_revenue_usd,
    ROUND(
        100.0 * avg_monthly_revenue_usd / NULLIF(AVG(avg_monthly_revenue_usd) OVER (), 0),
        1
    ) AS seasonality_index
FROM month_seasonality
ORDER BY month_num;

-- -----------------------------------------------------------------------------
-- 4. Seasonal performance by quarter & weekend vs. weekday comparison
-- -----------------------------------------------------------------------------
SELECT
    d.quarter_num,
    COUNT(DISTINCT s.order_id) AS total_orders,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(100.0 * SUM(s.net_revenue_usd) / SUM(SUM(s.net_revenue_usd)) OVER (), 2) AS revenue_share_pct,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct
FROM vw_clean_sales s
INNER JOIN dim_date d
    ON s.date_key = d.date_key
WHERE s.is_completed_sale = 1
GROUP BY d.quarter_num
ORDER BY d.quarter_num;

SELECT
    CASE WHEN d.is_weekend = 1 THEN 'Weekend' ELSE 'Weekday' END AS day_type,
    COUNT(DISTINCT d.calendar_date) AS active_days,
    COUNT(DISTINCT s.order_id) AS total_orders,
    ROUND(COUNT(DISTINCT s.order_id) / NULLIF(COUNT(DISTINCT d.calendar_date), 0), 1) AS avg_orders_per_day,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(s.net_revenue_usd) / NULLIF(COUNT(DISTINCT d.calendar_date), 0), 2) AS avg_revenue_per_day_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct
FROM vw_clean_sales s
INNER JOIN dim_date d
    ON s.date_key = d.date_key
WHERE s.is_completed_sale = 1
GROUP BY CASE WHEN d.is_weekend = 1 THEN 'Weekend' ELSE 'Weekday' END;

-- -----------------------------------------------------------------------------
-- 5. Discount impact on revenue and profitability
--    Buckets line-level discounts to evaluate margin compression vs. volume.
-- -----------------------------------------------------------------------------
SELECT
    CASE
        WHEN discount_pct = 0 THEN '0% (Full Price)'
        WHEN discount_pct <= 10 THEN '1% - 10%'
        WHEN discount_pct <= 20 THEN '11% - 20%'
        WHEN discount_pct <= 30 THEN '21% - 30%'
        ELSE 'Over 30%'
    END AS discount_band,
    COUNT(*) AS order_lines,
    SUM(quantity) AS units_sold,
    ROUND(SUM(gross_line_sales_usd), 2) AS gross_sales_usd,
    ROUND(SUM(discount_amount_usd), 2) AS discount_given_usd,
    ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(gross_profit_usd) / NULLIF(SUM(net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(AVG(gross_profit_usd), 2) AS avg_profit_per_line_usd,
    SUM(CASE WHEN gross_profit_usd < 0 THEN 1 ELSE 0 END) AS loss_making_lines
FROM vw_clean_sales
WHERE is_completed_sale = 1
GROUP BY
    CASE
        WHEN discount_pct = 0 THEN '0% (Full Price)'
        WHEN discount_pct <= 10 THEN '1% - 10%'
        WHEN discount_pct <= 20 THEN '11% - 20%'
        WHEN discount_pct <= 30 THEN '21% - 30%'
        ELSE 'Over 30%'
    END
ORDER BY MIN(discount_pct);

-- -----------------------------------------------------------------------------
-- 6. Market-level performance and YoY revenue trajectory
-- -----------------------------------------------------------------------------
WITH market_year AS (
    SELECT
        m.country,
        m.region_name,
        s.order_year,
        COUNT(DISTINCT s.order_id) AS total_orders,
        ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
        ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct
    FROM vw_clean_sales s
    INNER JOIN dim_market m
        ON s.market_id = m.market_id
    WHERE s.is_completed_sale = 1
    GROUP BY m.country, m.region_name, s.order_year
)
SELECT
    country,
    region_name,
    order_year,
    total_orders,
    net_revenue_usd,
    gross_profit_usd,
    gross_margin_pct,
    LAG(net_revenue_usd) OVER (PARTITION BY country ORDER BY order_year) AS prev_year_revenue_usd,
    ROUND(
        100.0 * (net_revenue_usd - LAG(net_revenue_usd) OVER (PARTITION BY country ORDER BY order_year))
        / NULLIF(LAG(net_revenue_usd) OVER (PARTITION BY country ORDER BY order_year), 0),
        2
    ) AS yoy_growth_pct
FROM market_year
ORDER BY country, order_year;

-- -----------------------------------------------------------------------------
-- 7. Revenue concentration by city (Top 15 cities + cumulative share)
-- -----------------------------------------------------------------------------
WITH city_revenue AS (
    SELECT
        g.city,
        m.country,
        COUNT(DISTINCT s.order_id) AS total_orders,
        ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd
    FROM vw_clean_sales s
    INNER JOIN dim_geography g
        ON s.geography_id = g.geography_id
    INNER JOIN dim_market m
        ON g.market_id = m.market_id
    WHERE s.is_completed_sale = 1
    GROUP BY g.city, m.country
),
ranked_cities AS (
    SELECT
        city,
        country,
        total_orders,
        net_revenue_usd,
        gross_profit_usd,
        RANK() OVER (ORDER BY net_revenue_usd DESC) AS revenue_rank,
        ROUND(100.0 * net_revenue_usd / SUM(net_revenue_usd) OVER (), 2) AS revenue_share_pct,
        ROUND(
            100.0 * SUM(net_revenue_usd) OVER (ORDER BY net_revenue_usd DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / SUM(net_revenue_usd) OVER (),
            2
        ) AS cumulative_revenue_share_pct
    FROM city_revenue
)
SELECT *
FROM ranked_cities
WHERE revenue_rank <= 15
ORDER BY revenue_rank;

-- -----------------------------------------------------------------------------
-- 8. Yearly profitability comparison (including discount & refund context)
-- -----------------------------------------------------------------------------
WITH yearly_sales AS (
    SELECT
        order_year,
        COUNT(DISTINCT order_id) AS delivered_orders,
        ROUND(SUM(gross_line_sales_usd), 2) AS gross_sales_usd,
        ROUND(SUM(discount_amount_usd), 2) AS total_discounts_usd,
        ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(cogs_usd), 2) AS cogs_usd,
        ROUND(SUM(gross_profit_usd), 2) AS gross_profit_usd,
        ROUND(SUM(shipping_fee_usd), 2) AS shipping_fees_usd
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY order_year
),
yearly_returns AS (
    SELECT
        d.calendar_year AS return_year,
        COUNT(*) AS return_lines,
        ROUND(SUM(fr.refund_amount_usd), 2) AS refund_amount_usd
    FROM fact_returns fr
    INNER JOIN dim_date d
        ON fr.date_key = d.date_key
    GROUP BY d.calendar_year
)
SELECT
    ys.order_year,
    ys.delivered_orders,
    ys.gross_sales_usd,
    ys.total_discounts_usd,
    ROUND(100.0 * ys.total_discounts_usd / NULLIF(ys.gross_sales_usd, 0), 2) AS effective_discount_pct,
    ys.net_revenue_usd,
    ys.cogs_usd,
    ys.gross_profit_usd,
    ROUND(100.0 * ys.gross_profit_usd / NULLIF(ys.net_revenue_usd, 0), 2) AS gross_margin_pct,
    ROUND(
        100.0 * (ys.net_revenue_usd - LAG(ys.net_revenue_usd) OVER (ORDER BY ys.order_year))
        / NULLIF(LAG(ys.net_revenue_usd) OVER (ORDER BY ys.order_year), 0),
        2
    ) AS yoy_revenue_growth_pct,
    COALESCE(yr.return_lines, 0) AS return_lines,
    COALESCE(yr.refund_amount_usd, 0) AS refund_amount_usd,
    ys.shipping_fees_usd
FROM yearly_sales ys
LEFT JOIN yearly_returns yr
    ON ys.order_year = yr.return_year
ORDER BY ys.order_year;
