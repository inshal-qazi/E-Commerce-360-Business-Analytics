-- =============================================================================
-- MetricRise E-Commerce Analytics | 01_business_understanding.sql
-- Purpose : Understand the database structure, operating period, entity scale,
--           grain of each fact table, and relational schema relationships.
-- Engine  : MySQL 8.0+
-- Schema  : ecommerce_portfolio (read-only exploration; no destructive actions)
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Inventory of all base tables in the database
--    Shows table name, storage engine, and approximate row count from metadata.
-- -----------------------------------------------------------------------------
SELECT
    table_name,
    table_type,
    engine,
    table_rows AS approx_row_count
FROM information_schema.tables
WHERE table_schema = 'ecommerce_portfolio'
ORDER BY table_type, table_name;

-- -----------------------------------------------------------------------------
-- 2. Business operating period (calendar coverage vs. actual transaction dates)
--    Verifies whether the sales period matches the calendar dimension range.
-- -----------------------------------------------------------------------------
SELECT
    'dim_date (Calendar)' AS date_source,
    MIN(calendar_date) AS start_date,
    MAX(calendar_date) AS end_date,
    COUNT(*) AS total_days
FROM dim_date
UNION ALL
SELECT
    'fact_sales (Order Date)' AS date_source,
    MIN(d.calendar_date) AS start_date,
    MAX(d.calendar_date) AS end_date,
    COUNT(DISTINCT d.calendar_date) AS active_days
FROM fact_sales fs
INNER JOIN dim_date d
    ON fs.date_key = d.date_key
UNION ALL
SELECT
    'fact_returns (Return Date)' AS date_source,
    MIN(d.calendar_date) AS start_date,
    MAX(d.calendar_date) AS end_date,
    COUNT(DISTINCT d.calendar_date) AS active_days
FROM fact_returns fr
INNER JOIN dim_date d
    ON fr.date_key = d.date_key;

-- -----------------------------------------------------------------------------
-- 3. Core transaction volume, unique orders, and order-line granularity
--    Grain of fact_sales: 1 row = 1 order line (sales_id).
--    One order_id can contain multiple order lines (sales_id).
-- -----------------------------------------------------------------------------
SELECT
    COUNT(*) AS total_sales_lines,
    COUNT(DISTINCT sales_id) AS distinct_sales_ids,
    COUNT(DISTINCT order_id) AS unique_orders,
    ROUND(COUNT(*) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS avg_lines_per_order,
    MIN(lines_in_order) AS min_lines_per_order,
    MAX(lines_in_order) AS max_lines_per_order
FROM fact_sales fs
CROSS JOIN (
    SELECT
        MIN(line_cnt) AS min_lines_per_order,
        MAX(line_cnt) AS max_lines_per_order
    FROM (
        SELECT order_id, COUNT(*) AS line_cnt
        FROM fact_sales
        GROUP BY order_id
    ) AS order_sizes
) AS sz
LIMIT 1;

-- Alternative clean version for order-line distribution
SELECT
    line_count AS lines_per_order,
    COUNT(*) AS number_of_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM (
    SELECT order_id, COUNT(*) AS line_count
    FROM fact_sales
    GROUP BY order_id
) AS order_line_counts
GROUP BY line_count
ORDER BY line_count;

-- -----------------------------------------------------------------------------
-- 4. Order status breakdown (line-level and unique-order-level)
--    Clarifies which records represent completed/realized sales ('Delivered').
-- -----------------------------------------------------------------------------
SELECT
    order_status,
    COUNT(*) AS sales_lines,
    COUNT(DISTINCT order_id) AS unique_orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_lines
FROM fact_sales
GROUP BY order_status
ORDER BY sales_lines DESC;

-- -----------------------------------------------------------------------------
-- 5. Scale of key business entities (customers, products, markets, etc.)
-- -----------------------------------------------------------------------------
SELECT 'Customers (total registered)' AS entity, COUNT(*) AS record_count FROM dim_customers
UNION ALL
SELECT 'Customers (with >= 1 order line)', COUNT(DISTINCT customer_id) FROM fact_sales
UNION ALL
SELECT 'Products (catalog SKUs)', COUNT(*) FROM dim_products
UNION ALL
SELECT 'Products (sold at least once)', COUNT(DISTINCT product_id) FROM fact_sales
UNION ALL
SELECT 'Categories', COUNT(*) FROM dim_category
UNION ALL
SELECT 'Markets (Countries)', COUNT(*) FROM dim_market
UNION ALL
SELECT 'Cities (Geography)', COUNT(*) FROM dim_geography
UNION ALL
SELECT 'Channels', COUNT(*) FROM dim_channels
UNION ALL
SELECT 'Warehouses', COUNT(*) FROM dim_warehouse
UNION ALL
SELECT 'Return Records', COUNT(*) FROM fact_returns
UNION ALL
SELECT 'Marketing Records (month x market x channel)', COUNT(*) FROM fact_marketing
UNION ALL
SELECT 'Target Records (month x market x category)', COUNT(*) FROM fact_targets;

-- -----------------------------------------------------------------------------
-- 6. Countries, regions, and city coverage
-- -----------------------------------------------------------------------------
SELECT
    m.market_id,
    m.region_name,
    m.country,
    COUNT(g.geography_id) AS city_count
FROM dim_market m
LEFT JOIN dim_geography g
    ON m.market_id = g.market_id
GROUP BY m.market_id, m.region_name, m.country
ORDER BY m.region_name, m.country;

-- -----------------------------------------------------------------------------
-- 7. Product categories, SKU counts, and price/cost ranges
-- -----------------------------------------------------------------------------
SELECT
    c.category_id,
    c.category_name,
    COUNT(p.product_id) AS sku_count,
    COUNT(DISTINCT p.brand) AS brand_count,
    MIN(p.list_price_usd) AS min_list_price_usd,
    MAX(p.list_price_usd) AS max_list_price_usd,
    ROUND(AVG(p.list_price_usd), 2) AS avg_list_price_usd,
    ROUND(AVG(p.standard_cost_usd), 2) AS avg_standard_cost_usd
FROM dim_category c
LEFT JOIN dim_products p
    ON c.category_id = p.category_id
GROUP BY c.category_id, c.category_name
ORDER BY c.category_id;

-- -----------------------------------------------------------------------------
-- 8. Marketing & sales channels
-- -----------------------------------------------------------------------------
SELECT
    ch.channel_id,
    ch.channel_name,
    ch.channel_type,
    COUNT(DISTINCT fs.order_id) AS orders_attributed,
    COUNT(DISTINCT fm.month_date_key) AS months_with_marketing_data
FROM dim_channels ch
LEFT JOIN fact_sales fs
    ON ch.channel_id = fs.channel_id
LEFT JOIN fact_marketing fm
    ON ch.channel_id = fm.channel_id
GROUP BY ch.channel_id, ch.channel_name, ch.channel_type
ORDER BY ch.channel_type, ch.channel_name;

-- -----------------------------------------------------------------------------
-- 9. Warehouse fulfillment network
-- -----------------------------------------------------------------------------
SELECT
    w.warehouse_id,
    w.warehouse_name,
    m.country,
    m.region_name,
    w.capacity_units
FROM dim_warehouse w
INNER JOIN dim_market m
    ON w.market_id = m.market_id
ORDER BY m.country, w.warehouse_id;

-- -----------------------------------------------------------------------------
-- 10. Database relationships (foreign keys documented in MySQL metadata)
--     Helps map star/snowflake joins and prepare the Power BI semantic model.
-- -----------------------------------------------------------------------------
SELECT
    kcu.table_name AS child_table,
    kcu.column_name AS fk_column,
    kcu.referenced_table_name AS parent_table,
    kcu.referenced_column_name AS pk_column,
    kcu.constraint_name
FROM information_schema.key_column_usage kcu
WHERE kcu.table_schema = 'ecommerce_portfolio'
  AND kcu.referenced_table_name IS NOT NULL
ORDER BY kcu.table_name, kcu.column_name;

-- -----------------------------------------------------------------------------
-- 11. Grain verification for fact_marketing and fact_targets
--     Confirms the documented composite unique grain of each aggregate fact table.
-- -----------------------------------------------------------------------------
SELECT
    'fact_marketing' AS table_name,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT CONCAT(month_date_key, '-', market_id, '-', channel_id)) AS unique_grain_keys,
    COUNT(DISTINCT month_date_key) AS distinct_months,
    COUNT(DISTINCT market_id) AS distinct_markets,
    COUNT(DISTINCT channel_id) AS distinct_channels_or_categories
FROM fact_marketing
UNION ALL
SELECT
    'fact_targets' AS table_name,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT CONCAT(month_date_key, '-', market_id, '-', category_id)) AS unique_grain_keys,
    COUNT(DISTINCT month_date_key) AS distinct_months,
    COUNT(DISTINCT market_id) AS distinct_markets,
    COUNT(DISTINCT category_id) AS distinct_channels_or_categories
FROM fact_targets;
