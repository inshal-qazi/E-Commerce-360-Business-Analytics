-- =============================================================================
-- MetricRise E-Commerce Analytics | 11_powerbi_preparation.sql
-- Purpose : Prepare clean, star-schema-friendly reporting views for Power BI
--           while preserving all 12 original base tables untouched.
--           Includes full semantic-model relationship guidance, ambiguity
--           warnings, role-playing date design, and double-counting prevention.
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales, vw_clean_customers).
-- =============================================================================

USE ecommerce_portfolio;

-- =============================================================================
-- SECTION A: CONFORMED DIMENSION VIEWS (Star-Schema Ready)
-- =============================================================================

-- 1. Conformed Date Dimension (order / ship / promised / delivery / return date)
CREATE OR REPLACE VIEW vw_pbi_dim_date AS
SELECT
    date_key,
    calendar_date,
    calendar_year,
    quarter_num,
    CONCAT('Q', quarter_num) AS quarter_label,
    CONCAT(calendar_year, '-Q', quarter_num) AS year_quarter,
    month_num,
    month_name,
    LEFT(month_name, 3) AS month_short,
    year_month_label,
    month_start,
    (YEAR(month_start) * 10000 + MONTH(month_start) * 100 + 1) AS month_date_key,
    day_of_month,
    weekday_name,
    is_weekend,
    CASE WHEN is_weekend = 1 THEN 'Weekend' ELSE 'Weekday' END AS day_type
FROM dim_date;

-- 2. Flattened Product Dimension (eliminates dim_products -> dim_category snowflake hop)
CREATE OR REPLACE VIEW vw_pbi_dim_products AS
SELECT
    p.product_id,
    p.sku,
    p.product_name,
    p.category_id,
    c.category_name,
    p.brand,
    p.standard_cost_usd,
    p.list_price_usd
FROM dim_products p
INNER JOIN dim_category c
    ON p.category_id = c.category_id;

-- 3. Flattened Geography Dimension (eliminates dim_geography -> dim_market snowflake hop)
CREATE OR REPLACE VIEW vw_pbi_dim_geography AS
SELECT
    g.geography_id,
    g.city,
    g.market_id,
    m.country,
    m.region_name
FROM dim_geography g
INNER JOIN dim_market m
    ON g.market_id = m.market_id;

-- 4. Clean Customer Dimension (keeps IDs only for modeling; avoid duplicate active paths)
CREATE OR REPLACE VIEW vw_pbi_dim_customers AS
SELECT
    c.customer_id,
    c.customer_name,
    c.gender,
    c.age,
    CASE
        WHEN c.age < 25 THEN '18-24'
        WHEN c.age < 35 THEN '25-34'
        WHEN c.age < 45 THEN '35-44'
        WHEN c.age < 55 THEN '45-54'
        WHEN c.age < 65 THEN '55-64'
        ELSE '65+'
    END AS age_group,
    c.geography_id AS customer_home_geography_id,
    c.market_id AS customer_home_market_id,
    c.customer_segment,
    c.registration_date,
    YEAR(c.registration_date) AS registration_year,
    c.acquisition_channel_id,
    c.loyalty_tier,
    c.annual_income_usd
FROM vw_clean_customers c;

-- 5. Warehouse Dimension (with country context)
CREATE OR REPLACE VIEW vw_pbi_dim_warehouse AS
SELECT
    w.warehouse_id,
    w.warehouse_name,
    w.market_id AS warehouse_market_id,
    m.country AS warehouse_country,
    w.capacity_units
FROM dim_warehouse w
INNER JOIN dim_market m
    ON w.market_id = m.market_id;

-- =============================================================================
-- SECTION B: FACT TABLE REPORTING VIEWS (Aligned Keys & Non-Destructive)
-- =============================================================================

-- 6. Sales Fact View (1 row = 1 order line; retains all statuses for complete reporting)
CREATE OR REPLACE VIEW vw_pbi_fact_sales AS
SELECT
    s.sales_id,
    s.order_id,
    s.date_key AS order_date_key,
    (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS order_month_date_key,
    s.ship_date_key,
    s.promised_date_key,
    s.delivery_date_key,
    s.customer_id,
    s.product_id,
    p.category_id,
    s.geography_id,
    s.market_id,
    s.channel_id,
    s.warehouse_id,
    s.order_status,
    s.payment_method,
    s.quantity,
    s.unit_price_usd,
    s.unit_cost_usd,
    s.discount_pct,
    s.shipping_fee_usd,
    s.gross_line_sales_usd,
    s.discount_amount_usd,
    s.net_revenue_usd,
    s.cogs_usd,
    s.gross_profit_usd,
    s.days_to_ship,
    s.delivery_days,
    s.delivery_variance_days,
    s.is_on_time_delivery,
    s.is_completed_sale,
    s.is_cancelled,
    s.is_pending,
    s.has_missing_fulfillment_date_anomaly
FROM vw_clean_sales s
INNER JOIN dim_products p
    ON s.product_id = p.product_id;

-- 7. Returns Fact View (1 row = 1 return record; separate from fact_sales)
CREATE OR REPLACE VIEW vw_pbi_fact_returns AS
SELECT
    r.return_id,
    r.sales_id,
    r.order_id,
    r.return_date_key,
    r.customer_id,
    r.product_id,
    p.category_id,
    r.geography_id,
    r.market_id,
    r.channel_id,
    r.warehouse_id,
    r.returned_quantity,
    r.original_quantity,
    r.return_type,
    r.refund_amount_usd,
    r.return_reason
FROM vw_clean_returns r
INNER JOIN dim_products p
    ON r.product_id = p.product_id;

-- 8. Marketing Fact View (grain: month_date_key x market_id x channel_id)
CREATE OR REPLACE VIEW vw_pbi_fact_marketing AS
SELECT
    marketing_id,
    month_date_key,
    market_id,
    channel_id,
    impressions,
    clicks,
    sessions,
    spend_usd
FROM fact_marketing;

-- 9. Targets Fact View (grain: month_date_key x market_id x category_id)
CREATE OR REPLACE VIEW vw_pbi_fact_targets AS
SELECT
    target_id,
    month_date_key,
    market_id,
    category_id,
    revenue_target_usd,
    gross_profit_target_usd
FROM fact_targets;

-- =============================================================================
-- SECTION C: POWER BI SEMANTIC MODEL ARCHITECTURE & RELATIONSHIP GUIDE
-- =============================================================================
/*
1. RECOMMENDED TABLES TO IMPORT INTO POWER BI
   Dimensions (1-side, unique keys):
     - vw_pbi_dim_date       (Mark as Date Table on calendar_date)
     - vw_pbi_dim_products   (PK: product_id)
     - vw_pbi_dim_geography  (PK: geography_id)
     - dim_market            (PK: market_id — shared across sales/marketing/targets)
     - dim_category          (PK: category_id — shared across products/targets)
     - dim_channels          (PK: channel_id)
     - vw_pbi_dim_warehouse  (PK: warehouse_id)
     - vw_pbi_dim_customers  (PK: customer_id)

   Facts (Many-side; hide foreign key columns in Report View):
     - vw_pbi_fact_sales     (Grain: sales_id / order line)
     - vw_pbi_fact_returns   (Grain: return_id / 1:1 with returned sales_id)
     - vw_pbi_fact_marketing (Grain: month_date_key x market_id x channel_id)
     - vw_pbi_fact_targets   (Grain: month_date_key x market_id x category_id)

2. RECOMMENDED RELATIONSHIPS (ALL 1:* SINGLE-DIRECTION: Dimension -> Fact)
   vw_pbi_fact_sales:
     - vw_pbi_dim_date[date_key]         1 -> * vw_pbi_fact_sales[order_date_key]     (ACTIVE)
     - vw_pbi_dim_date[date_key]         1 -> * vw_pbi_fact_sales[ship_date_key]      (INACTIVE)
     - vw_pbi_dim_date[date_key]         1 -> * vw_pbi_fact_sales[promised_date_key]  (INACTIVE)
     - vw_pbi_dim_date[date_key]         1 -> * vw_pbi_fact_sales[delivery_date_key]  (INACTIVE)
     - vw_pbi_dim_customers[customer_id] 1 -> * vw_pbi_fact_sales[customer_id]        (ACTIVE)
     - vw_pbi_dim_products[product_id]   1 -> * vw_pbi_fact_sales[product_id]         (ACTIVE)
     - vw_pbi_dim_geography[geography_id]1 -> * vw_pbi_fact_sales[geography_id]       (ACTIVE)
     - dim_market[market_id]             1 -> * vw_pbi_fact_sales[market_id]          (INACTIVE if geo->market active)
     - dim_channels[channel_id]          1 -> * vw_pbi_fact_sales[channel_id]         (ACTIVE)
     - vw_pbi_dim_warehouse[warehouse_id]1 -> * vw_pbi_fact_sales[warehouse_id]       (ACTIVE)

   vw_pbi_fact_returns:
     - vw_pbi_dim_date[date_key]         1 -> * vw_pbi_fact_returns[return_date_key]  (ACTIVE)
     - vw_pbi_dim_customers[customer_id] 1 -> * vw_pbi_fact_returns[customer_id]      (ACTIVE)
     - vw_pbi_dim_products[product_id]   1 -> * vw_pbi_fact_returns[product_id]       (ACTIVE)
     - vw_pbi_dim_geography[geography_id]1 -> * vw_pbi_fact_returns[geography_id]     (ACTIVE)
     - dim_channels[channel_id]          1 -> * vw_pbi_fact_returns[channel_id]       (ACTIVE)
     - vw_pbi_dim_warehouse[warehouse_id]1 -> * vw_pbi_fact_returns[warehouse_id]     (ACTIVE)

   vw_pbi_fact_marketing:
     - vw_pbi_dim_date[date_key]         1 -> * vw_pbi_fact_marketing[month_date_key] (ACTIVE)
     - dim_market[market_id]             1 -> * vw_pbi_fact_marketing[market_id]      (ACTIVE)
     - dim_channels[channel_id]          1 -> * vw_pbi_fact_marketing[channel_id]     (ACTIVE)

   vw_pbi_fact_targets:
     - vw_pbi_dim_date[date_key]         1 -> * vw_pbi_fact_targets[month_date_key]   (ACTIVE)
     - dim_market[market_id]             1 -> * vw_pbi_fact_targets[market_id]        (ACTIVE)
     - dim_category[category_id]         1 -> * vw_pbi_fact_targets[category_id]      (ACTIVE)

3. AMBIGUOUS RELATIONSHIPS TO AVOID
   - DO NOT leave both `vw_pbi_dim_customers -> vw_pbi_dim_geography` AND
     `vw_pbi_dim_geography -> vw_pbi_fact_sales` active at the same time.
     Filter orders by order geography (`vw_pbi_fact_sales[geography_id]`).
   - DO NOT link `vw_pbi_dim_customers[acquisition_channel_id]` actively to
     `dim_channels[channel_id]` while `vw_pbi_fact_sales[channel_id]` is active
     (keep acquisition channel inactive and activate via DAX USERELATIONSHIP).
   - DO NOT create active paths from `vw_pbi_dim_warehouse[warehouse_market_id]`
     to `dim_market[market_id]` if `dim_market` already filters `vw_pbi_fact_sales`.
   - DO NOT relate `vw_pbi_fact_sales` directly to `vw_pbi_fact_returns` in the
     model if both already share conformed dimensions; keep them as separate
     fact tables (constellation/galaxy schema) to prevent circular paths.
   - To filter sales/returns by `dim_market` AND `dim_category` cleanly across
     `fact_sales`, `fact_marketing`, and `fact_targets`, use `dim_market` and
     `dim_category` as shared conformed dimensions (do NOT duplicate them).

4. ROLE-PLAYING DATE GUIDANCE (Order Date vs. Delivery Date vs. Return Date)
   - Active relationship on `vw_pbi_fact_sales` uses `order_date_key`.
   - Use DAX `USERELATIONSHIP()` for alternate dates on sales, e.g.:
       Delivered Orders (by Delivery Date) =
           CALCULATE([Total Delivered Orders],
                     USERELATIONSHIP(vw_pbi_dim_date[date_key], vw_pbi_fact_sales[delivery_date_key]))
   - Active relationship on `vw_pbi_fact_returns` uses `return_date_key`, so
     refunds appear in the month the return occurred. If you need cohort-style
     return analysis tied to the original order month, create a DAX measure
     using TREATAS or a secondary inactive sales-date lookup.

5. PREVENTING DOUBLE-COUNTING ACROSS FACT TABLES
   - NEVER merge fact_marketing or fact_targets into fact_sales in Power Query;
     that repeats monthly spend/targets across thousands of order lines!
   - Always calculate KPIs from their own fact table and compare via conformed
     dimensions (`vw_pbi_dim_date`, `dim_market`, `dim_category`, `dim_channels`):
       Net Revenue = CALCULATE(SUM(vw_pbi_fact_sales[net_revenue_usd]),
                               vw_pbi_fact_sales[is_completed_sale] = 1)
       Marketing Spend = SUM(vw_pbi_fact_marketing[spend_usd])
       ROAS = DIVIDE([Net Revenue], [Marketing Spend])
       Revenue Target = SUM(vw_pbi_fact_targets[revenue_target_usd])
       Target Achievement % = DIVIDE([Net Revenue], [Revenue Target])
       Total Orders = CALCULATE(DISTINCTCOUNT(vw_pbi_fact_sales[order_id]),
                                vw_pbi_fact_sales[is_completed_sale] = 1)
       Total Refunds = SUM(vw_pbi_fact_returns[refund_amount_usd])
*/

-- Verification query: confirm all Power BI views return expected row counts
SELECT 'vw_pbi_dim_date' AS view_name, COUNT(*) AS row_count FROM vw_pbi_dim_date
UNION ALL SELECT 'vw_pbi_dim_products', COUNT(*) FROM vw_pbi_dim_products
UNION ALL SELECT 'vw_pbi_dim_geography', COUNT(*) FROM vw_pbi_dim_geography
UNION ALL SELECT 'vw_pbi_dim_customers', COUNT(*) FROM vw_pbi_dim_customers
UNION ALL SELECT 'vw_pbi_dim_warehouse', COUNT(*) FROM vw_pbi_dim_warehouse
UNION ALL SELECT 'vw_pbi_fact_sales', COUNT(*) FROM vw_pbi_fact_sales
UNION ALL SELECT 'vw_pbi_fact_returns', COUNT(*) FROM vw_pbi_fact_returns
UNION ALL SELECT 'vw_pbi_fact_marketing', COUNT(*) FROM vw_pbi_fact_marketing
UNION ALL SELECT 'vw_pbi_fact_targets', COUNT(*) FROM vw_pbi_fact_targets;
