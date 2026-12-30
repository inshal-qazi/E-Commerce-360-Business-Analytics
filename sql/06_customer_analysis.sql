-- =============================================================================
-- MetricRise E-Commerce Analytics | 06_customer_analysis.sql
-- Purpose : Customer intelligence covering active customers, new vs. returning,
--           repeat purchase rate, spending metrics, RFM segmentation, historical
--           lifetime revenue, cohort retention, and loyalty tier performance.
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales, vw_clean_customers).
--
-- IMPORTANT ANALYTICAL ASSUMPTIONS & LIMITATIONS:
--   1. Reference Date: Uses the maximum order date in the dataset (2025-12-31)
--      dynamically via MAX(order_date), so RFM recency is anchored consistently
--      to the end of the observed data window rather than today's clock.
--   2. Three-Year History Limitation: Transactions cover 2023-2025 only.
--      - "Historical Customer Lifetime Revenue" is observed 3-year revenue,
--        NOT true lifetime value (customers registered before 2023 may have
--        prior unseen purchases, and future purchases after 2025 are unknown).
--      - First-order-based cohorts treat a customer's first observed order in
--        2023-2025 as their acquisition month.
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Active customers, repeat purchase rate, and average customer spending
--    Based on completed (Delivered) orders only.
-- -----------------------------------------------------------------------------
WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id) AS order_count,
        SUM(quantity) AS total_units,
        ROUND(SUM(net_revenue_usd), 2) AS total_revenue_usd,
        ROUND(SUM(gross_profit_usd), 2) AS total_profit_usd
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY customer_id
)
SELECT
    (SELECT COUNT(*) FROM dim_customers) AS total_registered_customers,
    COUNT(*) AS active_customers,
    SUM(CASE WHEN order_count = 1 THEN 1 ELSE 0 END) AS one_time_customers,
    SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) AS repeat_customers,
    ROUND(100.0 * SUM(CASE WHEN order_count >= 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2) AS repeat_purchase_rate_pct,
    ROUND(AVG(order_count), 2) AS avg_orders_per_active_customer,
    ROUND(AVG(total_revenue_usd), 2) AS avg_historical_spend_per_customer_usd,
    ROUND(AVG(total_profit_usd), 2) AS avg_historical_profit_per_customer_usd
FROM customer_orders;

-- -----------------------------------------------------------------------------
-- 2. New vs. returning customers by month
--    A customer is "New" in the month of their first observed delivered order,
--    and "Returning" in all subsequent months they place a delivered order.
-- -----------------------------------------------------------------------------
WITH first_order AS (
    SELECT
        customer_id,
        MIN(order_month_start) AS first_order_month
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY customer_id
),
monthly_customer_activity AS (
    SELECT
        s.order_month_start,
        s.order_year_month,
        s.customer_id,
        CASE
            WHEN s.order_month_start = f.first_order_month THEN 'New'
            ELSE 'Returning'
        END AS customer_type,
        COUNT(DISTINCT s.order_id) AS orders_count,
        SUM(s.net_revenue_usd) AS revenue_usd
    FROM vw_clean_sales s
    INNER JOIN first_order f
        ON s.customer_id = f.customer_id
    WHERE s.is_completed_sale = 1
    GROUP BY s.order_month_start, s.order_year_month, s.customer_id, customer_type
)
SELECT
    order_year_month,
    COUNT(DISTINCT customer_id) AS active_customers,
    COUNT(DISTINCT CASE WHEN customer_type = 'New' THEN customer_id END) AS new_customers,
    COUNT(DISTINCT CASE WHEN customer_type = 'Returning' THEN customer_id END) AS returning_customers,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN customer_type = 'Returning' THEN customer_id END)
        / NULLIF(COUNT(DISTINCT customer_id), 0),
        2
    ) AS returning_customer_share_pct,
    ROUND(SUM(CASE WHEN customer_type = 'New' THEN revenue_usd ELSE 0 END), 2) AS new_customer_revenue_usd,
    ROUND(SUM(CASE WHEN customer_type = 'Returning' THEN revenue_usd ELSE 0 END), 2) AS returning_customer_revenue_usd
FROM monthly_customer_activity
GROUP BY order_year_month
ORDER BY order_year_month;

-- -----------------------------------------------------------------------------
-- 3. RFM segmentation (Recency, Frequency, Monetary)
--    Scores each active customer from 1 (lowest) to 5 (highest) using NTILE(5).
--    Recency is inverted so fewer days since last order = higher score (5).
--    Reference date = MAX(order_date) in completed sales (2025-12-31).
-- -----------------------------------------------------------------------------
WITH ref_date AS (
    SELECT MAX(order_date) AS analysis_ref_date
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
),
rfm_base AS (
    SELECT
        s.customer_id,
        DATEDIFF(r.analysis_ref_date, MAX(s.order_date)) AS recency_days,
        COUNT(DISTINCT s.order_id) AS frequency_orders,
        ROUND(SUM(s.net_revenue_usd), 2) AS monetary_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS historical_profit_usd
    FROM vw_clean_sales s
    CROSS JOIN ref_date r
    WHERE s.is_completed_sale = 1
    GROUP BY s.customer_id, r.analysis_ref_date
),
rfm_scores AS (
    SELECT
        customer_id,
        recency_days,
        frequency_orders,
        monetary_usd,
        historical_profit_usd,
        -- Fewer days since last purchase = better recency score (5)
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency_orders ASC, monetary_usd ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary_usd ASC) AS m_score
    FROM rfm_base
),
rfm_labeled AS (
    SELECT
        *,
        CONCAT(r_score, f_score, m_score) AS rfm_code,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 4 THEN 'Loyal Customers'
            WHEN r_score >= 4 AND f_score BETWEEN 2 AND 3 THEN 'Potential Loyalists'
            WHEN r_score >= 4 AND f_score = 1 THEN 'Recent Customers'
            WHEN r_score = 3 AND f_score <= 3 THEN 'Promising / Need Attention'
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3 THEN 'At Risk'
            WHEN r_score = 1 AND f_score >= 4 THEN 'Cannot Lose Them'
            ELSE 'Hibernating / Low Engagement'
        END AS rfm_segment
    FROM rfm_scores
)
SELECT
    rfm_segment,
    COUNT(*) AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS customer_share_pct,
    ROUND(AVG(recency_days), 1) AS avg_recency_days,
    ROUND(AVG(frequency_orders), 2) AS avg_frequency_orders,
    ROUND(AVG(monetary_usd), 2) AS avg_monetary_usd,
    ROUND(SUM(monetary_usd), 2) AS total_revenue_usd,
    ROUND(100.0 * SUM(monetary_usd) / SUM(SUM(monetary_usd)) OVER (), 2) AS revenue_share_pct
FROM rfm_labeled
GROUP BY rfm_segment
ORDER BY total_revenue_usd DESC;

-- -----------------------------------------------------------------------------
-- 4. Historical customer lifetime revenue distribution (top 20 + deciles)
--    Note: Strictly 3-year observed revenue (2023-2025).
-- -----------------------------------------------------------------------------
WITH customer_ltv AS (
    SELECT
        c.customer_id,
        c.customer_name,
        c.customer_segment,
        c.loyalty_tier,
        MIN(s.order_date) AS first_order_date,
        MAX(s.order_date) AS last_order_date,
        DATEDIFF(MAX(s.order_date), MIN(s.order_date)) AS observed_tenure_days,
        COUNT(DISTINCT s.order_id) AS total_orders,
        ROUND(SUM(s.net_revenue_usd), 2) AS historical_lifetime_revenue_usd,
        ROUND(SUM(s.gross_profit_usd), 2) AS historical_lifetime_profit_usd
    FROM vw_clean_sales s
    INNER JOIN vw_clean_customers c
        ON s.customer_id = c.customer_id
    WHERE s.is_completed_sale = 1
    GROUP BY c.customer_id, c.customer_name, c.customer_segment, c.loyalty_tier
)
SELECT *
FROM customer_ltv
ORDER BY historical_lifetime_revenue_usd DESC
LIMIT 20;

-- -----------------------------------------------------------------------------
-- 5. Monthly customer cohort retention (first 12 months of tenure)
--    Groups customers by their first observed delivered order month, then
--    measures what % placed another delivered order in Month +1, +2, ... +12.
-- -----------------------------------------------------------------------------
WITH first_purchase AS (
    SELECT
        customer_id,
        MIN(order_month_start) AS cohort_month
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
    GROUP BY customer_id
),
customer_months AS (
    SELECT DISTINCT
        s.customer_id,
        f.cohort_month,
        s.order_month_start,
        TIMESTAMPDIFF(MONTH, f.cohort_month, s.order_month_start) AS month_offset
    FROM vw_clean_sales s
    INNER JOIN first_purchase f
        ON s.customer_id = f.customer_id
    WHERE s.is_completed_sale = 1
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_id) AS cohort_size
    FROM first_purchase
    GROUP BY cohort_month
)
SELECT
    DATE_FORMAT(cm.cohort_month, '%Y-%m') AS cohort_year_month,
    cs.cohort_size,
    cm.month_offset,
    COUNT(DISTINCT cm.customer_id) AS retained_customers,
    ROUND(100.0 * COUNT(DISTINCT cm.customer_id) / NULLIF(cs.cohort_size, 0), 2) AS retention_rate_pct
FROM customer_months cm
INNER JOIN cohort_sizes cs
    ON cm.cohort_month = cs.cohort_month
WHERE cm.month_offset BETWEEN 0 AND 12
GROUP BY cm.cohort_month, cs.cohort_size, cm.month_offset
ORDER BY cm.cohort_month, cm.month_offset;

-- -----------------------------------------------------------------------------
-- 6. Loyalty tier & customer segment performance
-- -----------------------------------------------------------------------------
SELECT
    c.loyalty_tier,
    COUNT(DISTINCT c.customer_id) AS registered_customers,
    COUNT(DISTINCT s.customer_id) AS active_customers,
    COUNT(DISTINCT s.order_id) AS total_orders,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(SUM(s.net_revenue_usd) / NULLIF(COUNT(DISTINCT s.customer_id), 0), 2) AS avg_revenue_per_active_customer_usd,
    ROUND(SUM(s.net_revenue_usd) / NULLIF(COUNT(DISTINCT s.order_id), 0), 2) AS aov_usd
FROM vw_clean_customers c
LEFT JOIN vw_clean_sales s
    ON c.customer_id = s.customer_id
   AND s.is_completed_sale = 1
GROUP BY c.loyalty_tier
ORDER BY net_revenue_usd DESC;

SELECT
    c.customer_segment,
    COUNT(DISTINCT s.customer_id) AS active_customers,
    COUNT(DISTINCT s.order_id) AS total_orders,
    ROUND(SUM(s.net_revenue_usd), 2) AS net_revenue_usd,
    ROUND(SUM(s.gross_profit_usd), 2) AS gross_profit_usd,
    ROUND(100.0 * SUM(s.gross_profit_usd) / NULLIF(SUM(s.net_revenue_usd), 0), 2) AS gross_margin_pct,
    ROUND(SUM(s.net_revenue_usd) / NULLIF(COUNT(DISTINCT s.order_id), 0), 2) AS aov_usd
FROM vw_clean_customers c
INNER JOIN vw_clean_sales s
    ON c.customer_id = s.customer_id
WHERE s.is_completed_sale = 1
GROUP BY c.customer_segment
ORDER BY net_revenue_usd DESC;
