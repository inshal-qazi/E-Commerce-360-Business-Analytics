-- =============================================================================
-- MetricRise E-Commerce Analytics | 02_data_validation.sql
-- Purpose : Audit row counts, primary key uniqueness, missing values (valid vs.
--           unexpected), invalid numeric ranges, referential integrity, date
--           consistency, return-quantity integrity, and customer timeline logic.
-- Engine  : MySQL 8.0+
-- Schema  : ecommerce_portfolio (read-only audit; does not alter any data)
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Expected vs. actual row counts across all 12 tables
-- -----------------------------------------------------------------------------
WITH actual_counts AS (
    SELECT 'dim_date' AS table_name, 1096 AS expected_rows, COUNT(*) AS actual_rows FROM dim_date
    UNION ALL SELECT 'dim_market', 5, COUNT(*) FROM dim_market
    UNION ALL SELECT 'dim_geography', 50, COUNT(*) FROM dim_geography
    UNION ALL SELECT 'dim_channels', 8, COUNT(*) FROM dim_channels
    UNION ALL SELECT 'dim_category', 5, COUNT(*) FROM dim_category
    UNION ALL SELECT 'dim_warehouse', 10, COUNT(*) FROM dim_warehouse
    UNION ALL SELECT 'dim_customers', 10000, COUNT(*) FROM dim_customers
    UNION ALL SELECT 'dim_products', 1000, COUNT(*) FROM dim_products
    UNION ALL SELECT 'fact_sales', 100000, COUNT(*) FROM fact_sales
    UNION ALL SELECT 'fact_returns', 8350, COUNT(*) FROM fact_returns
    UNION ALL SELECT 'fact_marketing', 1440, COUNT(*) FROM fact_marketing
    UNION ALL SELECT 'fact_targets', 900, COUNT(*) FROM fact_targets
)
SELECT
    table_name,
    expected_rows,
    actual_rows,
    actual_rows - expected_rows AS variance,
    CASE WHEN actual_rows = expected_rows THEN 'PASS' ELSE 'REVIEW' END AS check_status
FROM actual_counts
ORDER BY table_name;

-- -----------------------------------------------------------------------------
-- 2. Duplicate primary key check across all 12 tables
--    Zero duplicates expected because PRIMARY KEY constraints are defined.
-- -----------------------------------------------------------------------------
SELECT 'dim_date' AS table_name, COUNT(*) - COUNT(DISTINCT date_key) AS duplicate_pk_count FROM dim_date
UNION ALL SELECT 'dim_market', COUNT(*) - COUNT(DISTINCT market_id) FROM dim_market
UNION ALL SELECT 'dim_geography', COUNT(*) - COUNT(DISTINCT geography_id) FROM dim_geography
UNION ALL SELECT 'dim_channels', COUNT(*) - COUNT(DISTINCT channel_id) FROM dim_channels
UNION ALL SELECT 'dim_category', COUNT(*) - COUNT(DISTINCT category_id) FROM dim_category
UNION ALL SELECT 'dim_warehouse', COUNT(*) - COUNT(DISTINCT warehouse_id) FROM dim_warehouse
UNION ALL SELECT 'dim_customers', COUNT(*) - COUNT(DISTINCT customer_id) FROM dim_customers
UNION ALL SELECT 'dim_products', COUNT(*) - COUNT(DISTINCT product_id) FROM dim_products
UNION ALL SELECT 'fact_sales', COUNT(*) - COUNT(DISTINCT sales_id) FROM fact_sales
UNION ALL SELECT 'fact_returns', COUNT(*) - COUNT(DISTINCT return_id) FROM fact_returns
UNION ALL SELECT 'fact_marketing', COUNT(*) - COUNT(DISTINCT marketing_id) FROM fact_marketing
UNION ALL SELECT 'fact_targets', COUNT(*) - COUNT(DISTINCT target_id) FROM fact_targets;

-- Also verify composite uniqueness on aggregate facts and 1:1 return link
SELECT
    'fact_returns.sales_id (must be 1:1)' AS uniqueness_check,
    COUNT(*) - COUNT(DISTINCT sales_id) AS duplicate_count
FROM fact_returns
UNION ALL
SELECT
    'fact_marketing (month x market x channel)',
    COUNT(*) - COUNT(DISTINCT CONCAT(month_date_key, '-', market_id, '-', channel_id))
FROM fact_marketing
UNION ALL
SELECT
    'fact_targets (month x market x category)',
    COUNT(*) - COUNT(DISTINCT CONCAT(month_date_key, '-', market_id, '-', category_id))
FROM fact_targets
UNION ALL
SELECT
    'dim_products.sku',
    COUNT(*) - COUNT(DISTINCT sku)
FROM dim_products;

-- -----------------------------------------------------------------------------
-- 3. Missing values (NULL / blank) audit
--    Important distinction: NULL ship/promised/delivery dates on 'Cancelled' or
--    'Pending' orders are EXPECTED business behavior, NOT data quality errors.
-- -----------------------------------------------------------------------------
-- 3a. dim_customers missing values
SELECT
    SUM(CASE WHEN customer_name IS NULL OR TRIM(customer_name) = '' THEN 1 ELSE 0 END) AS null_name,
    SUM(CASE WHEN gender IS NULL OR TRIM(gender) = '' THEN 1 ELSE 0 END) AS null_gender,
    SUM(CASE WHEN age IS NULL THEN 1 ELSE 0 END) AS null_age,
    SUM(CASE WHEN customer_segment IS NULL OR TRIM(customer_segment) = '' THEN 1 ELSE 0 END) AS null_segment,
    SUM(CASE WHEN registration_date IS NULL THEN 1 ELSE 0 END) AS null_registration_date,
    SUM(CASE WHEN loyalty_tier IS NULL OR TRIM(loyalty_tier) = '' THEN 1 ELSE 0 END) AS null_loyalty_tier,
    SUM(CASE WHEN annual_income_usd IS NULL THEN 1 ELSE 0 END) AS null_annual_income
FROM dim_customers;

-- 3b. dim_products missing values
SELECT
    SUM(CASE WHEN sku IS NULL OR TRIM(sku) = '' THEN 1 ELSE 0 END) AS null_sku,
    SUM(CASE WHEN product_name IS NULL OR TRIM(product_name) = '' THEN 1 ELSE 0 END) AS null_product_name,
    SUM(CASE WHEN brand IS NULL OR TRIM(brand) = '' THEN 1 ELSE 0 END) AS null_brand,
    SUM(CASE WHEN standard_cost_usd IS NULL THEN 1 ELSE 0 END) AS null_standard_cost,
    SUM(CASE WHEN list_price_usd IS NULL THEN 1 ELSE 0 END) AS null_list_price
FROM dim_products;

-- 3c. fact_sales date NULLs broken down by order_status
--     Delivered rows with NULL dates = potential data quality issue (REVIEW).
--     Cancelled/Pending rows with NULL dates = legitimate missing values (VALID).
SELECT
    order_status,
    COUNT(*) AS total_lines,
    SUM(CASE WHEN ship_date_key IS NULL THEN 1 ELSE 0 END) AS null_ship_date,
    SUM(CASE WHEN promised_date_key IS NULL THEN 1 ELSE 0 END) AS null_promised_date,
    SUM(CASE WHEN delivery_date_key IS NULL THEN 1 ELSE 0 END) AS null_delivery_date,
    CASE
        WHEN order_status = 'Delivered'
             AND (SUM(CASE WHEN ship_date_key IS NULL THEN 1 ELSE 0 END) > 0
                  OR SUM(CASE WHEN delivery_date_key IS NULL THEN 1 ELSE 0 END) > 0)
            THEN 'REVIEW: Unexpected NULL on Delivered'
        WHEN order_status IN ('Cancelled', 'Pending')
            THEN 'VALID: Lifecycle-appropriate NULLs'
        ELSE 'PASS'
    END AS validation_note
FROM fact_sales
GROUP BY order_status
ORDER BY order_status;

-- -----------------------------------------------------------------------------
-- 4. Invalid quantities, prices, costs, discounts, and shipping fees
-- -----------------------------------------------------------------------------
SELECT
    'fact_sales: quantity <= 0' AS rule_check,
    COUNT(*) AS violation_count
FROM fact_sales WHERE quantity <= 0
UNION ALL
SELECT 'fact_sales: unit_price_usd <= 0', COUNT(*) FROM fact_sales WHERE unit_price_usd <= 0
UNION ALL
SELECT 'fact_sales: unit_cost_usd < 0', COUNT(*) FROM fact_sales WHERE unit_cost_usd < 0
UNION ALL
SELECT 'fact_sales: unit_cost_usd > unit_price_usd', COUNT(*) FROM fact_sales WHERE unit_cost_usd > unit_price_usd
UNION ALL
SELECT 'fact_sales: discount_pct < 0 OR > 100', COUNT(*) FROM fact_sales WHERE discount_pct < 0 OR discount_pct > 100
UNION ALL
SELECT 'fact_sales: shipping_fee_usd < 0', COUNT(*) FROM fact_sales WHERE shipping_fee_usd < 0
UNION ALL
SELECT 'dim_products: list_price_usd <= 0', COUNT(*) FROM dim_products WHERE list_price_usd <= 0
UNION ALL
SELECT 'dim_products: standard_cost_usd < 0', COUNT(*) FROM dim_products WHERE standard_cost_usd < 0
UNION ALL
SELECT 'dim_products: standard_cost_usd > list_price_usd', COUNT(*) FROM dim_products WHERE standard_cost_usd > list_price_usd
UNION ALL
SELECT 'fact_returns: returned_quantity <= 0', COUNT(*) FROM fact_returns WHERE returned_quantity <= 0
UNION ALL
SELECT 'fact_returns: refund_amount_usd < 0', COUNT(*) FROM fact_returns WHERE refund_amount_usd < 0
UNION ALL
SELECT 'fact_marketing: negative metrics', COUNT(*) FROM fact_marketing
WHERE impressions < 0 OR clicks < 0 OR sessions < 0 OR spend_usd < 0
UNION ALL
SELECT 'fact_marketing: clicks > impressions', COUNT(*) FROM fact_marketing WHERE clicks > impressions
UNION ALL
SELECT 'fact_marketing: sessions > clicks', COUNT(*) FROM fact_marketing WHERE sessions > clicks
UNION ALL
SELECT 'fact_targets: negative targets', COUNT(*) FROM fact_targets
WHERE revenue_target_usd < 0 OR gross_profit_target_usd < 0;

-- Check actual numeric ranges (min/max) for sanity
SELECT
    MIN(quantity) AS min_qty,
    MAX(quantity) AS max_qty,
    MIN(unit_price_usd) AS min_price,
    MAX(unit_price_usd) AS max_price,
    MIN(unit_cost_usd) AS min_cost,
    MAX(unit_cost_usd) AS max_cost,
    MIN(discount_pct) AS min_discount_pct,
    MAX(discount_pct) AS max_discount_pct,
    MIN(shipping_fee_usd) AS min_shipping_usd,
    MAX(shipping_fee_usd) AS max_shipping_usd
FROM fact_sales;

-- -----------------------------------------------------------------------------
-- 5. Referential integrity checks (orphan foreign keys)
--    Verifies that every child FK points to an existing parent PK.
-- -----------------------------------------------------------------------------
SELECT 'fact_sales -> dim_date (order date)' AS fk_check, COUNT(*) AS orphan_rows
FROM fact_sales fs LEFT JOIN dim_date d ON fs.date_key = d.date_key WHERE d.date_key IS NULL
UNION ALL
SELECT 'fact_sales -> dim_customers', COUNT(*)
FROM fact_sales fs LEFT JOIN dim_customers c ON fs.customer_id = c.customer_id WHERE c.customer_id IS NULL
UNION ALL
SELECT 'fact_sales -> dim_products', COUNT(*)
FROM fact_sales fs LEFT JOIN dim_products p ON fs.product_id = p.product_id WHERE p.product_id IS NULL
UNION ALL
SELECT 'fact_sales -> dim_geography', COUNT(*)
FROM fact_sales fs LEFT JOIN dim_geography g ON fs.geography_id = g.geography_id WHERE g.geography_id IS NULL
UNION ALL
SELECT 'fact_sales -> dim_channels', COUNT(*)
FROM fact_sales fs LEFT JOIN dim_channels ch ON fs.channel_id = ch.channel_id WHERE ch.channel_id IS NULL
UNION ALL
SELECT 'fact_sales -> dim_warehouse', COUNT(*)
FROM fact_sales fs LEFT JOIN dim_warehouse w ON fs.warehouse_id = w.warehouse_id WHERE w.warehouse_id IS NULL
UNION ALL
SELECT 'fact_returns -> fact_sales', COUNT(*)
FROM fact_returns fr LEFT JOIN fact_sales fs ON fr.sales_id = fs.sales_id WHERE fs.sales_id IS NULL
UNION ALL
SELECT 'fact_marketing -> dim_market', COUNT(*)
FROM fact_marketing fm LEFT JOIN dim_market m ON fm.market_id = m.market_id WHERE m.market_id IS NULL
UNION ALL
SELECT 'fact_targets -> dim_category', COUNT(*)
FROM fact_targets ft LEFT JOIN dim_category c ON ft.category_id = c.category_id WHERE c.category_id IS NULL;

-- -----------------------------------------------------------------------------
-- 6. Inconsistent order, ship, promised, and delivery dates
--    Uses calendar_date from dim_date so comparisons are true date arithmetic.
-- -----------------------------------------------------------------------------
SELECT
    'ship_date < order_date' AS date_check,
    COUNT(*) AS violation_count
FROM fact_sales fs
INNER JOIN dim_date od ON fs.date_key = od.date_key
INNER JOIN dim_date sd ON fs.ship_date_key = sd.date_key
WHERE sd.calendar_date < od.calendar_date
UNION ALL
SELECT 'delivery_date < ship_date', COUNT(*)
FROM fact_sales fs
INNER JOIN dim_date sd ON fs.ship_date_key = sd.date_key
INNER JOIN dim_date dd ON fs.delivery_date_key = dd.date_key
WHERE dd.calendar_date < sd.calendar_date
UNION ALL
SELECT 'delivery_date < order_date', COUNT(*)
FROM fact_sales fs
INNER JOIN dim_date od ON fs.date_key = od.date_key
INNER JOIN dim_date dd ON fs.delivery_date_key = dd.date_key
WHERE dd.calendar_date < od.calendar_date
UNION ALL
SELECT 'promised_date < order_date', COUNT(*)
FROM fact_sales fs
INNER JOIN dim_date od ON fs.date_key = od.date_key
INNER JOIN dim_date pd ON fs.promised_date_key = pd.date_key
WHERE pd.calendar_date < od.calendar_date
UNION ALL
SELECT 'return_date < order_date', COUNT(*)
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
INNER JOIN dim_date rd ON fr.date_key = rd.date_key
INNER JOIN dim_date od ON fs.date_key = od.date_key
WHERE rd.calendar_date < od.calendar_date
UNION ALL
SELECT 'return_date < delivery_date', COUNT(*)
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
INNER JOIN dim_date rd ON fr.date_key = rd.date_key
INNER JOIN dim_date dd ON fs.delivery_date_key = dd.date_key
WHERE rd.calendar_date < dd.calendar_date;

-- -----------------------------------------------------------------------------
-- 7. Return integrity: quantity, order status, and refund reasonableness
-- -----------------------------------------------------------------------------
SELECT
    'returned_quantity > purchased_quantity' AS return_check,
    COUNT(*) AS violation_count
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
WHERE fr.returned_quantity > fs.quantity
UNION ALL
SELECT 'returns on non-Delivered orders', COUNT(*)
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
WHERE fs.order_status <> 'Delivered'
UNION ALL
SELECT 'mismatched order_id between returns & sales', COUNT(*)
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
WHERE fr.order_id <> fs.order_id
UNION ALL
SELECT 'mismatched customer_id between returns & sales', COUNT(*)
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
WHERE fr.customer_id <> fs.customer_id
UNION ALL
SELECT 'mismatched product_id between returns & sales', COUNT(*)
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
WHERE fr.product_id <> fs.product_id
UNION ALL
SELECT 'refund_amount > net line revenue (+$0.05 rounding tolerance)', COUNT(*)
FROM fact_returns fr
INNER JOIN fact_sales fs ON fr.sales_id = fs.sales_id
WHERE fr.refund_amount_usd > (fs.quantity * fs.unit_price_usd * (1 - fs.discount_pct / 100.0)) + 0.05;

-- -----------------------------------------------------------------------------
-- 8. Customer registration dates occurring after purchase dates
-- -----------------------------------------------------------------------------
SELECT
    COUNT(*) AS lines_before_registration,
    COUNT(DISTINCT fs.order_id) AS orders_before_registration,
    COUNT(DISTINCT fs.customer_id) AS affected_customers
FROM fact_sales fs
INNER JOIN dim_customers c ON fs.customer_id = c.customer_id
INNER JOIN dim_date d ON fs.date_key = d.date_key
WHERE d.calendar_date < c.registration_date;

-- Sample of any customers with purchases before registration (returns 0 rows if clean)
SELECT
    fs.sales_id,
    fs.order_id,
    fs.customer_id,
    c.registration_date,
    d.calendar_date AS order_date,
    DATEDIFF(c.registration_date, d.calendar_date) AS days_before_registration
FROM fact_sales fs
INNER JOIN dim_customers c ON fs.customer_id = c.customer_id
INNER JOIN dim_date d ON fs.date_key = d.date_key
WHERE d.calendar_date < c.registration_date
ORDER BY days_before_registration DESC
LIMIT 20;

-- -----------------------------------------------------------------------------
-- 9. Cross-table consistency: order_id should have consistent order metadata
--    Verifies that all lines of the same order share date, customer, status.
-- -----------------------------------------------------------------------------
SELECT
    COUNT(*) AS orders_with_inconsistent_header_fields
FROM (
    SELECT order_id
    FROM fact_sales
    GROUP BY order_id
    HAVING COUNT(DISTINCT date_key) > 1
        OR COUNT(DISTINCT customer_id) > 1
        OR COUNT(DISTINCT geography_id) > 1
        OR COUNT(DISTINCT channel_id) > 1
        OR COUNT(DISTINCT order_status) > 1
) AS bad_orders;
