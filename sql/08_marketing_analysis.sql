-- =============================================================================
-- MetricRise E-Commerce Analytics | 08_marketing_analysis.sql
-- Purpose : Evaluate marketing spend, CPC, ROAS, estimated conversion rates,
--           channel revenue, customer acquisition performance, and efficiency
--           by country.
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales).
--
-- IMPORTANT GRAIN & ESTIMATION NOTES:
--   1. Grain Alignment (Zero Duplication): fact_marketing is at the grain of
--      (month_date_key x market_id x channel_id). Sales are ALWAYS aggregated
--      to that exact grain in a CTE BEFORE joining to fact_marketing.
--   2. Estimated Metrics: Because this dataset has aggregated marketing traffic
--      rather than session-level clickstream logs, metrics combining
--      fact_sales orders/customers with fact_marketing clicks/sessions/spend
--      are clearly prefixed with "est_" to indicate they are proxy estimates.
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Overall marketing spend, traffic, and efficiency KPIs (2023-2025)
-- -----------------------------------------------------------------------------
WITH marketing_agg AS (
    SELECT
        month_date_key,
        market_id,
        channel_id,
        impressions,
        clicks,
        sessions,
        spend_usd
    FROM fact_marketing
),
sales_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        s.channel_id,
        COUNT(DISTINCT s.order_id) AS delivered_orders,
        ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd
    FROM vw_clean_sales s
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        s.channel_id
)
SELECT
    SUM(m.impressions) AS total_impressions,
    SUM(m.clicks) AS total_clicks,
    SUM(m.sessions) AS total_sessions,
    ROUND(SUM(m.spend_usd), 2) AS total_spend_usd,
    ROUND(100.0 * SUM(m.clicks) / NULLIF(SUM(m.impressions), 0), 2) AS ctr_pct,
    ROUND(SUM(m.spend_usd) / NULLIF(SUM(m.clicks), 0), 2) AS cpc_usd,
    COALESCE(SUM(s.delivered_orders), 0) AS total_delivered_orders,
    ROUND(COALESCE(SUM(s.net_revenue_usd), 0), 2) AS total_net_revenue_usd,
    ROUND(COALESCE(SUM(s.gross_profit_usd), 0), 2) AS total_gross_profit_usd,
    ROUND(COALESCE(SUM(s.net_revenue_usd), 0) / NULLIF(SUM(m.spend_usd), 0), 2) AS roas,
    ROUND(COALESCE(SUM(s.gross_profit_usd), 0) / NULLIF(SUM(m.spend_usd), 0), 2) AS profit_roas,
    ROUND(100.0 * COALESCE(SUM(s.delivered_orders), 0) / NULLIF(SUM(m.sessions), 0), 2) AS est_session_conversion_rate_pct,
    ROUND(100.0 * COALESCE(SUM(s.delivered_orders), 0) / NULLIF(SUM(m.clicks), 0), 2) AS est_click_conversion_rate_pct
FROM marketing_agg m
LEFT JOIN sales_agg s
    ON m.month_date_key = s.month_date_key
   AND m.market_id = s.market_id
   AND m.channel_id = s.channel_id;

-- -----------------------------------------------------------------------------
-- 2. Channel-level marketing spend, CPC, ROAS, and estimated conversion rate
-- -----------------------------------------------------------------------------
WITH sales_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        s.channel_id,
        COUNT(DISTINCT s.order_id) AS delivered_orders,
        SUM(s.net_revenue_usd) AS net_revenue_usd,
        SUM(s.gross_profit_usd) AS gross_profit_usd
    FROM vw_clean_sales s
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        s.channel_id
),
aligned AS (
    SELECT
        m.channel_id,
        m.impressions,
        m.clicks,
        m.sessions,
        m.spend_usd,
        COALESCE(s.delivered_orders, 0) AS delivered_orders,
        COALESCE(s.net_revenue_usd, 0) AS net_revenue_usd,
        COALESCE(s.gross_profit_usd, 0) AS gross_profit_usd
    FROM fact_marketing m
    LEFT JOIN sales_agg s
        ON m.month_date_key = s.month_date_key
       AND m.market_id = s.market_id
       AND m.channel_id = s.channel_id
)
SELECT
    ch.channel_name,
    ch.channel_type,
    SUM(a.impressions) AS impressions,
    SUM(a.clicks) AS clicks,
    SUM(a.sessions) AS sessions,
    ROUND(SUM(a.spend_usd), 2) AS spend_usd,
    ROUND(SUM(a.spend_usd) / NULLIF(SUM(a.clicks), 0), 2) AS cpc_usd,
    ROUND(100.0 * SUM(a.clicks) / NULLIF(SUM(a.impressions), 0), 2) AS ctr_pct,
    SUM(a.delivered_orders) AS delivered_orders,
    ROUND(SUM(a.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(100.0 * SUM(a.net_revenue_usd) / SUM(SUM(a.net_revenue_usd)) OVER (), 2) AS revenue_share_pct,
    ROUND(SUM(a.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(SUM(a.net_revenue_usd) / NULLIF(SUM(a.spend_usd), 0), 2) AS roas,
    ROUND(SUM(a.gross_profit_usd) / NULLIF(SUM(a.spend_usd), 0), 2) AS gross_profit_roas,
    ROUND(100.0 * SUM(a.delivered_orders) / NULLIF(SUM(a.sessions), 0), 2) AS est_session_cvr_pct
FROM aligned a
INNER JOIN dim_channels ch
    ON a.channel_id = ch.channel_id
GROUP BY ch.channel_name, ch.channel_type
ORDER BY net_revenue_usd DESC;

-- -----------------------------------------------------------------------------
-- 3. Marketing efficiency by country (market)
-- -----------------------------------------------------------------------------
WITH sales_agg AS (
    SELECT
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1) AS month_date_key,
        s.market_id,
        s.channel_id,
        COUNT(DISTINCT s.order_id) AS delivered_orders,
        SUM(s.net_revenue_usd) AS net_revenue_usd,
        SUM(s.gross_profit_usd) AS gross_profit_usd
    FROM vw_clean_sales s
    WHERE s.is_completed_sale = 1
    GROUP BY
        (YEAR(s.order_month_start) * 10000 + MONTH(s.order_month_start) * 100 + 1),
        s.market_id,
        s.channel_id
),
aligned AS (
    SELECT
        m.market_id,
        m.impressions,
        m.clicks,
        m.sessions,
        m.spend_usd,
        COALESCE(s.delivered_orders, 0) AS delivered_orders,
        COALESCE(s.net_revenue_usd, 0) AS net_revenue_usd,
        COALESCE(s.gross_profit_usd, 0) AS gross_profit_usd
    FROM fact_marketing m
    LEFT JOIN sales_agg s
        ON m.month_date_key = s.month_date_key
       AND m.market_id = s.market_id
       AND m.channel_id = s.channel_id
)
SELECT
    mk.region_name,
    mk.country,
    ROUND(SUM(a.spend_usd), 2) AS total_spend_usd,
    SUM(a.clicks) AS total_clicks,
    ROUND(SUM(a.spend_usd) / NULLIF(SUM(a.clicks), 0), 2) AS cpc_usd,
    SUM(a.delivered_orders) AS delivered_orders,
    ROUND(SUM(a.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(a.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(SUM(a.net_revenue_usd) / NULLIF(SUM(a.spend_usd), 0), 2) AS roas,
    ROUND(SUM(a.gross_profit_usd) / NULLIF(SUM(a.spend_usd), 0), 2) AS profit_roas,
    ROUND(100.0 * SUM(a.delivered_orders) / NULLIF(SUM(a.sessions), 0), 2) AS est_session_cvr_pct
FROM aligned a
INNER JOIN dim_market mk
    ON a.market_id = mk.market_id
GROUP BY mk.region_name, mk.country
ORDER BY roas DESC;

-- -----------------------------------------------------------------------------
-- 4. Customer acquisition performance by acquisition_channel_id
--    Estimated CAC uses total spend in 2023-2025 divided by customers acquired
--    (registered) during 2023-2025 on that channel.
-- -----------------------------------------------------------------------------
WITH channel_spend_2023_2025 AS (
    SELECT
        channel_id,
        ROUND(SUM(spend_usd), 2) AS spend_2023_2025_usd
    FROM fact_marketing
    GROUP BY channel_id
),
acquired_customers AS (
    SELECT
        c.acquisition_channel_id AS channel_id,
        COUNT(*) AS total_registered_customers,
        SUM(CASE WHEN c.registration_date BETWEEN '2023-01-01' AND '2025-12-31' THEN 1 ELSE 0 END) AS registered_2023_2025
    FROM dim_customers c
    GROUP BY c.acquisition_channel_id
),
customer_value AS (
    SELECT
        c.acquisition_channel_id AS channel_id,
        COUNT(DISTINCT s.customer_id) AS active_customers,
        COUNT(DISTINCT s.order_id) AS total_orders,
        ROUND(SUM(s.net_revenue_usd), 2) AS historical_revenue_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS historical_profit_usd
    FROM dim_customers c
    INNER JOIN vw_clean_sales s
        ON c.customer_id = s.customer_id
    WHERE s.is_completed_sale = 1
    GROUP BY c.acquisition_channel_id
)
SELECT
    ch.channel_name,
    ch.channel_type,
    ac.total_registered_customers,
    ac.registered_2023_2025,
    COALESCE(cs.spend_2023_2025_usd, 0) AS spend_2023_2025_usd,
    ROUND(COALESCE(cs.spend_2023_2025_usd, 0) / NULLIF(ac.registered_2023_2025, 0), 2) AS est_cac_usd,
    COALESCE(cv.active_customers, 0) AS active_customers,
    COALESCE(cv.historical_revenue_usd, 0) AS historical_revenue_usd,
    ROUND(COALESCE(cv.historical_revenue_usd, 0) / NULLIF(cv.active_customers, 0), 2) AS avg_rev_per_active_customer_usd
FROM dim_channels ch
LEFT JOIN acquired_customers ac
    ON ch.channel_id = ac.channel_id
LEFT JOIN channel_spend_2023_2025 cs
    ON ch.channel_id = cs.channel_id
LEFT JOIN customer_value cv
    ON ch.channel_id = cv.channel_id
ORDER BY est_cac_usd ASC;

-- -----------------------------------------------------------------------------
-- 5. Monthly marketing spend vs. attributed revenue trend (all 36 months)
-- -----------------------------------------------------------------------------
WITH monthly_mkt AS (
    SELECT
        d.year_month_label,
        ROUND(SUM(m.spend_usd), 2) AS monthly_spend_usd,
        SUM(m.clicks) AS monthly_clicks,
        SUM(m.sessions) AS monthly_sessions
    FROM fact_marketing m
    INNER JOIN dim_date d
        ON m.month_date_key = d.date_key
    GROUP BY d.year_month_label
),
monthly_sales AS (
    SELECT
        order_year_month AS year_month_label,
        COUNT(DISTINCT order_id) AS delivered_orders,
        ROUND(SUM(net_revenue_usd), 2) AS monthly_revenue_usd
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY order_year_month
)
SELECT
    mm.year_month_label,
    mm.monthly_spend_usd,
    mm.monthly_clicks,
    mm.monthly_sessions,
    COALESCE(ms.delivered_orders, 0) AS delivered_orders,
    COALESCE(ms.monthly_revenue_usd, 0) AS monthly_revenue_usd,
    ROUND(COALESCE(ms.monthly_revenue_usd, 0) / NULLIF(mm.monthly_spend_usd, 0), 2) AS monthly_roas,
    ROUND(mm.monthly_spend_usd / NULLIF(mm.monthly_clicks, 0), 2) AS monthly_cpc_usd
FROM monthly_mkt mm
LEFT JOIN monthly_sales ms
    ON mm.year_month_label = ms.year_month_label
ORDER BY mm.year_month_label;
