-- =============================================================================
-- MetricRise E-Commerce Analytics | 03_data_cleaning.sql
-- Purpose : Apply non-destructive standardization and quality flagging using
--           views. Original base tables are preserved completely intact.
--           Cancelled/pending orders and lifecycle-appropriate NULL dates are
--           NOT deleted or artificially filled.
-- Engine  : MySQL 8.0+
-- Schema  : ecommerce_portfolio
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- FINANCIAL METRIC DEFINITIONS (used consistently across all downstream SQL)
--   gross_line_sales_usd = quantity * unit_price_usd
--   discount_amount_usd  = quantity * unit_price_usd * (discount_pct / 100.0)
--   net_revenue_usd      = quantity * unit_price_usd * (1 - discount_pct / 100.0)
--                          (product revenue after % discount; excludes shipping & refunds)
--   cogs_usd             = quantity * unit_cost_usd
--   gross_profit_usd     = net_revenue_usd - cogs_usd
--   shipping_fee_usd     = tracked separately (allocated per order line in source)
--   refund_amount_usd    = tracked separately from fact_returns
--   Realized sales rule  = order_status = 'Delivered'
-- -----------------------------------------------------------------------------

-- -----------------------------------------------------------------------------
-- 1. Pre-cleaning diagnostic: confirm which text fields have whitespace,
--    casing inconsistencies, or unexpected categorical values.
--    Do NOT invent cleaning problems where the data is already standardized.
-- -----------------------------------------------------------------------------
SELECT 'order_status' AS field_name, order_status AS raw_value, COUNT(*) AS row_count
FROM fact_sales
GROUP BY order_status
UNION ALL
SELECT 'payment_method', payment_method, COUNT(*)
FROM fact_sales
GROUP BY payment_method
UNION ALL
SELECT 'return_reason', return_reason, COUNT(*)
FROM fact_returns
GROUP BY return_reason
UNION ALL
SELECT 'loyalty_tier', COALESCE(loyalty_tier, '(NULL)'), COUNT(*)
FROM dim_customers
GROUP BY COALESCE(loyalty_tier, '(NULL)')
UNION ALL
SELECT 'customer_segment', COALESCE(customer_segment, '(NULL)'), COUNT(*)
FROM dim_customers
GROUP BY COALESCE(customer_segment, '(NULL)')
ORDER BY field_name, row_count DESC;

-- Check for leading/trailing whitespace in key text columns
SELECT 'dim_customers.customer_name' AS column_name, COUNT(*) AS whitespace_issues
FROM dim_customers WHERE customer_name <> TRIM(customer_name)
UNION ALL
SELECT 'dim_products.product_name', COUNT(*)
FROM dim_products WHERE product_name <> TRIM(product_name)
UNION ALL
SELECT 'dim_products.brand', COUNT(*)
FROM dim_products WHERE brand <> TRIM(brand)
UNION ALL
SELECT 'dim_geography.city', COUNT(*)
FROM dim_geography WHERE city <> TRIM(city)
UNION ALL
SELECT 'fact_sales.order_status', COUNT(*)
FROM fact_sales WHERE order_status <> TRIM(order_status)
UNION ALL
SELECT 'fact_returns.return_reason', COUNT(*)
FROM fact_returns WHERE return_reason <> TRIM(return_reason);

-- -----------------------------------------------------------------------------
-- 2. Non-destructive clean sales view: vw_clean_sales
--    - Keeps ALL 100,000 rows (Delivered, Cancelled, Pending) for full lineage.
--    - Trims text fields defensively.
--    - Exposes reusable financial columns and boolean quality/lifecycle flags.
--    - Computes delivery timing only when the relevant dates exist.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_clean_sales AS
SELECT
    fs.sales_id,
    fs.order_id,
    fs.date_key,
    od.calendar_date AS order_date,
    od.month_start AS order_month_start,
    od.year_month_label AS order_year_month,
    od.calendar_year AS order_year,
    od.quarter_num AS order_quarter,
    fs.customer_id,
    fs.product_id,
    fs.geography_id,
    g.market_id,
    fs.channel_id,
    fs.warehouse_id,
    fs.quantity,
    fs.unit_price_usd,
    fs.unit_cost_usd,
    fs.discount_pct,
    fs.shipping_fee_usd,
    TRIM(fs.order_status) AS order_status,
    TRIM(fs.payment_method) AS payment_method,
    fs.ship_date_key,
    sd.calendar_date AS ship_date,
    fs.promised_date_key,
    pd.calendar_date AS promised_date,
    fs.delivery_date_key,
    dd.calendar_date AS delivery_date,

    -- Standardized financial metrics (line-level; exclude shipping & refunds)
    ROUND(fs.quantity * fs.unit_price_usd, 2) AS gross_line_sales_usd,
    ROUND(fs.quantity * fs.unit_price_usd * (fs.discount_pct / 100.0), 2) AS discount_amount_usd,
    ROUND(fs.quantity * fs.unit_price_usd * (1 - fs.discount_pct / 100.0), 2) AS net_revenue_usd,
    ROUND(fs.quantity * fs.unit_cost_usd, 2) AS cogs_usd,
    ROUND(
        (fs.quantity * fs.unit_price_usd * (1 - fs.discount_pct / 100.0))
        - (fs.quantity * fs.unit_cost_usd),
        2
    ) AS gross_profit_usd,

    -- Operational delivery metrics (NULL when dates are not applicable/missing)
    CASE
        WHEN sd.calendar_date IS NOT NULL AND od.calendar_date IS NOT NULL
            THEN DATEDIFF(sd.calendar_date, od.calendar_date)
    END AS days_to_ship,
    CASE
        WHEN dd.calendar_date IS NOT NULL AND od.calendar_date IS NOT NULL
            THEN DATEDIFF(dd.calendar_date, od.calendar_date)
    END AS delivery_days,
    CASE
        WHEN dd.calendar_date IS NOT NULL AND pd.calendar_date IS NOT NULL
            THEN DATEDIFF(dd.calendar_date, pd.calendar_date)
    END AS delivery_variance_days,
    CASE
        WHEN TRIM(fs.order_status) = 'Delivered'
             AND dd.calendar_date IS NOT NULL
             AND pd.calendar_date IS NOT NULL
            THEN CASE WHEN dd.calendar_date <= pd.calendar_date THEN 1 ELSE 0 END
    END AS is_on_time_delivery,

    -- Analytical lifecycle & data-quality flags
    CASE WHEN TRIM(fs.order_status) = 'Delivered' THEN 1 ELSE 0 END AS is_completed_sale,
    CASE WHEN TRIM(fs.order_status) = 'Cancelled' THEN 1 ELSE 0 END AS is_cancelled,
    CASE WHEN TRIM(fs.order_status) = 'Pending' THEN 1 ELSE 0 END AS is_pending,
    CASE
        WHEN TRIM(fs.order_status) = 'Delivered'
             AND (fs.ship_date_key IS NULL OR fs.promised_date_key IS NULL OR fs.delivery_date_key IS NULL)
            THEN 1
        ELSE 0
    END AS has_missing_fulfillment_date_anomaly
FROM fact_sales fs
INNER JOIN dim_date od
    ON fs.date_key = od.date_key
INNER JOIN dim_geography g
    ON fs.geography_id = g.geography_id
LEFT JOIN dim_date sd
    ON fs.ship_date_key = sd.date_key
LEFT JOIN dim_date pd
    ON fs.promised_date_key = pd.date_key
LEFT JOIN dim_date dd
    ON fs.delivery_date_key = dd.date_key;

-- -----------------------------------------------------------------------------
-- 3. Non-destructive clean customers view: vw_clean_customers
--    Standardizes text fields and provides readable fallback labels only if
--    optional demographic attributes are NULL (original table unchanged).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_clean_customers AS
SELECT
    c.customer_id,
    TRIM(c.customer_name) AS customer_name,
    COALESCE(NULLIF(TRIM(c.gender), ''), 'Unknown') AS gender,
    c.age,
    c.geography_id,
    g.market_id,
    COALESCE(NULLIF(TRIM(c.customer_segment), ''), 'Unassigned') AS customer_segment,
    c.registration_date,
    c.acquisition_channel_id,
    COALESCE(NULLIF(TRIM(c.loyalty_tier), ''), 'None') AS loyalty_tier,
    c.annual_income_usd
FROM dim_customers c
INNER JOIN dim_geography g
    ON c.geography_id = g.geography_id;

-- -----------------------------------------------------------------------------
-- 4. Non-destructive clean returns view: vw_clean_returns
--    Joins return date calendar attributes and flags full vs. partial returns.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_clean_returns AS
SELECT
    fr.return_id,
    fr.sales_id,
    fr.order_id,
    fr.date_key AS return_date_key,
    rd.calendar_date AS return_date,
    rd.month_start AS return_month_start,
    rd.year_month_label AS return_year_month,
    fr.customer_id,
    fr.product_id,
    fr.geography_id,
    g.market_id,
    fr.channel_id,
    fr.warehouse_id,
    fr.returned_quantity,
    fs.quantity AS original_quantity,
    CASE
        WHEN fr.returned_quantity = fs.quantity THEN 'Full Line Return'
        WHEN fr.returned_quantity < fs.quantity THEN 'Partial Line Return'
        ELSE 'Quantity Anomaly'
    END AS return_type,
    fr.refund_amount_usd,
    TRIM(fr.return_reason) AS return_reason
FROM fact_returns fr
INNER JOIN fact_sales fs
    ON fr.sales_id = fs.sales_id
INNER JOIN dim_date rd
    ON fr.date_key = rd.date_key
INNER JOIN dim_geography g
    ON fr.geography_id = g.geography_id;

-- -----------------------------------------------------------------------------
-- 5. Exception review view: vw_sales_lifecycle_exceptions
--    Surfaces only confirmed/potential lifecycle anomalies (e.g., Delivered
--    rows missing fulfillment dates, or date sequence inversions) without
--    dropping or fabricating any values.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_sales_lifecycle_exceptions AS
SELECT
    sales_id,
    order_id,
    order_status,
    order_date,
    ship_date,
    promised_date,
    delivery_date,
    CASE
        WHEN order_status = 'Delivered' AND ship_date IS NULL THEN 'Delivered missing ship_date'
        WHEN order_status = 'Delivered' AND promised_date IS NULL THEN 'Delivered missing promised_date'
        WHEN order_status = 'Delivered' AND delivery_date IS NULL THEN 'Delivered missing delivery_date'
        WHEN ship_date IS NOT NULL AND ship_date < order_date THEN 'ship_date before order_date'
        WHEN delivery_date IS NOT NULL AND ship_date IS NOT NULL AND delivery_date < ship_date THEN 'delivery_date before ship_date'
        WHEN delivery_date IS NOT NULL AND delivery_date < order_date THEN 'delivery_date before order_date'
        ELSE 'Other lifecycle check'
    END AS exception_reason
FROM vw_clean_sales
WHERE (order_status = 'Delivered' AND (ship_date IS NULL OR promised_date IS NULL OR delivery_date IS NULL))
   OR (ship_date IS NOT NULL AND ship_date < order_date)
   OR (delivery_date IS NOT NULL AND ship_date IS NOT NULL AND delivery_date < ship_date)
   OR (delivery_date IS NOT NULL AND delivery_date < order_date);

-- Quick audit of created exception view (run after creating the views above)
SELECT
    exception_reason,
    COUNT(*) AS affected_lines,
    COUNT(DISTINCT order_id) AS affected_orders
FROM vw_sales_lifecycle_exceptions
GROUP BY exception_reason
ORDER BY affected_lines DESC;
