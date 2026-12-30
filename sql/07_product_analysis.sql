-- =============================================================================
-- MetricRise E-Commerce Analytics | 07_product_analysis.sql
-- Purpose : Product intelligence including top/bottom SKUs, category margins,
--           ranking, Pareto (80/20) concentration, return rates, discount
--           sensitivity, and loss-making products.
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales).
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Top 20 and Bottom 20 products by net revenue (delivered sales)
-- -----------------------------------------------------------------------------
WITH product_perf AS (
    SELECT
        p.product_id,
        p.sku,
        p.product_name,
        c.category_name,
        p.brand,
        COUNT(DISTINCT s.order_id) AS orders_count,
        SUM(s.quantity) AS units_sold,
        ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
        ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
        ROUND(AVG(s.discount_pct), 2) AS avg_discount_pct
    FROM dim_products p
    INNER JOIN dim_category c
        ON p.category_id = c.category_id
    LEFT JOIN vw_clean_sales s
        ON p.product_id = s.product_id
       AND s.is_completed_sale = 1
    GROUP BY p.product_id, p.sku, p.product_name, c.category_name, p.brand
)
SELECT 'Top 20' AS ranking_group, product_id, sku, product_name, category_name, brand,
       COALESCE(units_sold, 0) AS units_sold,
       COALESCE(net_revenue_usd, 0) AS net_revenue_usd,
       COALESCE(gross_profit_usd, 0) AS gross_profit_usd,
       gross_margin_pct,
       avg_discount_pct
FROM product_perf
ORDER BY net_revenue_usd DESC
LIMIT 20;

WITH product_perf AS (
    SELECT
        p.product_id,
        p.sku,
        p.product_name,
        c.category_name,
        p.brand,
        COALESCE(SUM(s.quantity), 0) AS units_sold,
        ROUND(COALESCE(SUM(s.net_revenue_usd), 0), 2) AS net_revenue_usd,
        ROUND(COALESCE(SUM(s.gross_profit_usd), 0), 2) AS gross_profit_usd,
        ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
        ROUND(AVG(s.discount_pct), 2) AS avg_discount_pct
    FROM dim_products p
    INNER JOIN dim_category c
        ON p.category_id = c.category_id
    LEFT JOIN vw_clean_sales s
        ON p.product_id = s.product_id
       AND s.is_completed_sale = 1
    GROUP BY p.product_id, p.sku, p.product_name, c.category_name, p.brand
)
SELECT 'Bottom 20' AS ranking_group, product_id, sku, product_name, category_name, brand,
       units_sold, net_revenue_usd, gross_profit_usd, gross_margin_pct, avg_discount_pct
FROM product_perf
ORDER BY net_revenue_usd ASC
LIMIT 20;

-- -----------------------------------------------------------------------------
-- 2. Category profitability summary & average brand count
-- -----------------------------------------------------------------------------
SELECT
    c.category_name,
    COUNT(DISTINCT p.product_id) AS catalog_skus,
    COUNT(DISTINCT p.brand) AS distinct_brands,
    SUM(s.quantity) AS units_sold,
    ROUND(SUM(s.gross_line_sales_usd), 2) AS gross_sales_usd,
    ROUND(SUM(s.discount_amount_usd), 2) AS total_discounts_usd,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(s.cogs_usd), 2) AS total_cogs_usd,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(100.0 * SUM(s.gross_profit_usd) / SUM(SUM(s.gross_profit_usd)) OVER (), 2) AS profit_share_pct
FROM vw_clean_sales s
INNER JOIN dim_products p
    ON s.product_id = p.product_id
INNER JOIN dim_category c
    ON p.category_id = c.category_id
WHERE s.is_completed_sale = 1
GROUP BY c.category_name
ORDER BY gross_profit_usd DESC;

-- -----------------------------------------------------------------------------
-- 3. Product ranking within each category (Top 5 per category)
-- -----------------------------------------------------------------------------
WITH cat_product_sales AS (
    SELECT
        c.category_name,
        p.sku,
        p.product_name,
        p.brand,
        SUM(s.quantity) AS units_sold,
        ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
        DENSE_RANK() OVER (PARTITION BY c.category_name ORDER BY SUM(s.net_revenue_usd) DESC) AS rank_in_category
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    INNER JOIN dim_category c
        ON p.category_id = c.category_id
    WHERE s.is_completed_sale = 1
    GROUP BY c.category_name, p.sku, p.product_name, p.brand
)
SELECT *
FROM cat_product_sales
WHERE rank_in_category <= 5
ORDER BY category_name, rank_in_category;

-- -----------------------------------------------------------------------------
-- 4. Pareto (80/20) revenue concentration analysis across products
--    Classifies SKUs into A (top ~80% revenue), B (next 15%), C (bottom 5%).
-- -----------------------------------------------------------------------------
WITH product_rev AS (
    SELECT
        p.product_id,
        p.sku,
        p.product_name,
        c.category_name,
        ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd
    FROM vw_clean_sales s
    INNER JOIN dim_products p
        ON s.product_id = p.product_id
    INNER JOIN dim_category c
        ON p.category_id = c.category_id
    WHERE s.is_completed_sale = 1
    GROUP BY p.product_id, p.sku, p.product_name, c.category_name
),
pareto AS (
    SELECT
        product_id,
        sku,
        product_name,
        category_name,
        net_revenue_usd,
        SUM(net_revenue_usd) OVER (ORDER BY net_revenue_usd DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(net_revenue_usd) OVER (), 0) AS cumulative_share
    FROM product_rev
),
abc_classified AS (
    SELECT
        *,
        CASE
            WHEN cumulative_share <= 0.80 THEN 'A (Top 80% Revenue)'
            WHEN cumulative_share <= 0.95 THEN 'B (Next 15% Revenue)'
            ELSE 'C (Bottom 5% Revenue)'
        END AS abc_class
    FROM pareto
)
SELECT
    abc_class,
    COUNT(*) AS sku_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS sku_share_pct,
    ROUND(SUM(net_revenue_usd), 2) AS total_revenue_usd,
    ROUND(100.0 * SUM(net_revenue_usd) / SUM(SUM(net_revenue_usd)) OVER (), 2) AS revenue_share_pct
FROM abc_classified
GROUP BY abc_class
ORDER BY abc_class;

-- -----------------------------------------------------------------------------
-- 5. Product return rates (aggregated separately before joining to avoid fanout)
--    Shows Top 20 highest return-rate SKUs with at least 20 delivered units sold.
-- -----------------------------------------------------------------------------
WITH product_sales AS (
    SELECT
        product_id,
        SUM(quantity) AS delivered_units_sold,
        ROUND(SUM(net_revenue_usd), 2) AS net_revenue_usd
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY product_id
),
product_returns AS (
    SELECT
        product_id,
        COUNT(*) AS return_lines,
        SUM(returned_quantity) AS units_returned,
        ROUND(SUM(refund_amount_usd), 2) AS refund_amount_usd
    FROM fact_returns
    GROUP BY product_id
)
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    ps.delivered_units_sold,
    COALESCE(pr.units_returned, 0) AS units_returned,
    ROUND(100.0 * COALESCE(pr.units_returned, 0) / NULLIF(ps.delivered_units_sold, 0), 2) AS unit_return_rate_pct,
    ps.net_revenue_usd,
    COALESCE(pr.refund_amount_usd, 0) AS refund_amount_usd
FROM product_sales ps
INNER JOIN dim_products p
    ON ps.product_id = p.product_id
INNER JOIN dim_category c
    ON p.category_id = c.category_id
LEFT JOIN product_returns pr
    ON ps.product_id = pr.product_id
WHERE ps.delivered_units_sold >= 20
ORDER BY unit_return_rate_pct DESC, units_returned DESC
LIMIT 20;

-- -----------------------------------------------------------------------------
-- 6. Category-level discount sensitivity (Full Price vs. Discounted sales)
-- -----------------------------------------------------------------------------
SELECT
    c.category_name,
    CASE WHEN s.discount_pct = 0 THEN 'Full Price (0%)' ELSE 'Discounted (>0%)' END AS pricing_type,
    COUNT(*) AS order_lines,
    SUM(s.quantity) AS units_sold,
    ROUND(AVG(s.discount_pct), 2) AS avg_discount_pct,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct
FROM vw_clean_sales s
INNER JOIN dim_products p
    ON s.product_id = p.product_id
INNER JOIN dim_category c
    ON p.category_id = c.category_id
WHERE s.is_completed_sale = 1
GROUP BY c.category_name, CASE WHEN s.discount_pct = 0 THEN 'Full Price (0%)' ELSE 'Discounted (>0%)' END
ORDER BY c.category_name, pricing_type;

-- -----------------------------------------------------------------------------
-- 7. Loss-making products & lines (where gross_profit_usd < 0)
-- -----------------------------------------------------------------------------
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    c.category_name,
    COUNT(*) AS total_lines,
    SUM(CASE WHEN s.gross_profit_usd < 0 THEN 1 ELSE 0 END) AS loss_making_lines,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(s.gross_profit_usd), 2) AS net_gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(AVG(s.discount_pct), 2) AS avg_discount_pct
FROM vw_clean_sales s
INNER JOIN dim_products p
    ON s.product_id = p.product_id
INNER JOIN dim_category c
    ON p.category_id = c.category_id
WHERE s.is_completed_sale = 1
GROUP BY p.product_id, p.sku, p.product_name, c.category_name
HAVING SUM(s.gross_profit_usd) < 0 OR SUM(CASE WHEN s.gross_profit_usd < 0 THEN 1 ELSE 0 END) > 0
ORDER BY net_gross_profit_usd ASC, loss_making_lines DESC
LIMIT 25;
