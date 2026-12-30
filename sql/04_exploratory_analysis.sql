-- =============================================================================
-- MetricRise E-Commerce Analytics | 04_exploratory_analysis.sql
-- Purpose : High-level business KPIs and distributions across time, country,
--           and product category. Realized sales = order_status = 'Delivered'.
--           Shipping fees and refunds are reported separately for transparency.
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales).
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Executive KPI snapshot (completed/delivered sales only)
--    Shipping fees and refunds are shown separately from product net revenue.
-- -----------------------------------------------------------------------------
WITH sales_kpis AS (
    SELECT
        COUNT(*) AS delivered_sales_lines,
        COUNT(DISTINCT order_id) AS delivered_orders,
        COUNT(DISTINCT customer_id) AS active_customers,
        SUM(quantity) AS total_units_sold,
        ROUND(SUM(gross_line_sales_usd), 2) AS gross_sales_usd,
        ROUND(SUM(discount_amount_usd), 2) AS total_discounts_usd,
        ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(cogs_usd), 2) AS total_cogs_usd,
        ROUND(SUM(gross_profit_usd), 2) AS gross_profit_usd,
        ROUND(SUM(shipping_fee_usd), 2) AS shipping_fees_usd
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
),
returns_kpis AS (
    SELECT
        COUNT(*) AS return_lines,
        ROUND(SUM(refund_amount_usd), 2) AS total_refunds_usd
    FROM fact_returns
)
SELECT
    s.delivered_orders,
    s.delivered_sales_lines,
    s.active_customers,
    s.total_units_sold,
    s.gross_sales_usd,
    s.total_discounts_usd,
    s.net_revenue_usd,
    s.total_cogs_usd,
    s.gross_profit_usd,
    ROUND(100.0 * s.gross_profit_usd / NULLIF(s.net_revenue_usd, 0), 2) AS gross_profit_margin_pct,
    ROUND(s.net_revenue_usd / NULLIF(s.delivered_orders, 0), 2) AS avg_order_value_usd,
    ROUND(s.total_units_sold / NULLIF(s.delivered_orders, 0), 2) AS avg_units_per_order,
    ROUND(100.0 * s.total_discounts_usd / NULLIF(s.gross_sales_usd, 0), 2) AS avg_discount_rate_pct,
    s.shipping_fees_usd,
    r.return_lines,
    r.total_refunds_usd,
    ROUND(s.net_revenue_usd - r.total_refunds_usd, 2) AS net_revenue_after_refunds_usd
FROM sales_kpis s
CROSS JOIN returns_kpis r;

-- -----------------------------------------------------------------------------
-- 2. Yearly performance summary (2023-2025)
-- -----------------------------------------------------------------------------
SELECT
    order_year,
    COUNT(DISTINCT order_id) AS total_orders,
    COUNT(DISTINCT customer_id) AS active_customers,
    SUM(quantity) AS units_sold,
    ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(cogs_usd), 2) AS total_cogs_usd,
    ROUND(SUM(gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(gross_profit_usd) / NULLIF(SUM(net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(SUM(net_revenue_usd) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS aov_usd,
    ROUND(SUM(shipping_fee_usd), 2) AS shipping_fees_usd
FROM vw_clean_sales
WHERE is_completed_sale = 1
GROUP BY order_year
ORDER BY order_year;

-- -----------------------------------------------------------------------------
-- 3. Monthly performance trend (all 36 months)
-- -----------------------------------------------------------------------------
SELECT
    order_year_month,
    order_year,
    MONTH(order_month_start) AS month_num,
    COUNT(DISTINCT order_id) AS total_orders,
    SUM(quantity) AS units_sold,
    ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(cogs_usd), 2) AS total_cogs_usd,
    ROUND(SUM(gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(gross_profit_usd) / NULLIF(SUM(net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(SUM(net_revenue_usd) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS aov_usd
FROM vw_clean_sales
WHERE is_completed_sale = 1
GROUP BY order_year_month, order_year, MONTH(order_month_start)
ORDER BY order_year_month;

-- -----------------------------------------------------------------------------
-- 4. Sales distribution by country (market) and region
-- -----------------------------------------------------------------------------
SELECT
    m.region_name,
    m.country,
    COUNT(DISTINCT s.order_id) AS total_orders,
    COUNT(DISTINCT s.customer_id) AS unique_customers,
    SUM(s.quantity) AS units_sold,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(100.0 * SUM(s.net_revenue_usd) / SUM(SUM(s.net_revenue_usd)) OVER (), 2) AS revenue_share_pct,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(SUM(s.net_revenue_usd) / NULLIF(COUNT(DISTINCT s.order_id), 0), 2) AS aov_usd
FROM vw_clean_sales s
INNER JOIN dim_market m
    ON s.market_id = m.market_id
WHERE s.is_completed_sale = 1
GROUP BY m.region_name, m.country
ORDER BY net_revenue_usd DESC;

-- -----------------------------------------------------------------------------
-- 5. Sales distribution by product category
-- -----------------------------------------------------------------------------
SELECT
    c.category_name,
    COUNT(DISTINCT s.order_id) AS orders_containing_category,
    SUM(s.quantity) AS units_sold,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(100.0 * SUM(s.net_revenue_usd) / SUM(SUM(s.net_revenue_usd)) OVER (), 2) AS revenue_share_pct,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(AVG(s.discount_pct), 2) AS avg_discount_pct
FROM vw_clean_sales s
INNER JOIN dim_products p
    ON s.product_id = p.product_id
INNER JOIN dim_category c
    ON p.category_id = c.category_id
WHERE s.is_completed_sale = 1
GROUP BY c.category_name
ORDER BY net_revenue_usd DESC;

-- -----------------------------------------------------------------------------
-- 6. Country x Category revenue matrix (long format for easy pivoting / BI)
-- -----------------------------------------------------------------------------
SELECT
    m.country,
    c.category_name,
    COUNT(DISTINCT s.order_id) AS total_orders,
    SUM(s.quantity) AS units_sold,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct
FROM vw_clean_sales s
INNER JOIN dim_market m
    ON s.market_id = m.market_id
INNER JOIN dim_products p
    ON s.product_id = p.product_id
INNER JOIN dim_category c
    ON p.category_id = c.category_id
WHERE s.is_completed_sale = 1
GROUP BY m.country, c.category_name
ORDER BY m.country, net_revenue_usd DESC;

-- -----------------------------------------------------------------------------
-- 7. Payment method distribution (delivered orders)
-- -----------------------------------------------------------------------------
SELECT
    payment_method,
    COUNT(DISTINCT order_id) AS unique_orders,
    ROUND(100.0 * COUNT(DISTINCT order_id) / SUM(COUNT(DISTINCT order_id)) OVER (), 2) AS order_share_pct,
    ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(net_revenue_usd) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS aov_usd
FROM vw_clean_sales
WHERE is_completed_sale = 1
GROUP BY payment_method
ORDER BY unique_orders DESC;
