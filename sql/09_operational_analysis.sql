-- =============================================================================
-- MetricRise E-Commerce Analytics | 09_operational_analysis.sql
-- Purpose : Analyze delivery performance (average delivery time, on-time rate,
--           late deliveries), warehouse performance, cancelled orders, return
--           rates, refund amounts, and common return reasons.
-- Engine  : MySQL 8.0+
-- Depends : Run 03_data_cleaning.sql first (uses vw_clean_sales, vw_clean_returns).
-- =============================================================================

USE ecommerce_portfolio;

-- -----------------------------------------------------------------------------
-- 1. Overall delivery SLA & fulfillment summary (Delivered orders with dates)
--    Counted at order-level (distinct order_id) to avoid multi-line weighting.
-- -----------------------------------------------------------------------------
WITH order_delivery AS (
    SELECT
        order_id,
        MAX(days_to_ship) AS days_to_ship,
        MAX(delivery_days) AS delivery_days,
        MAX(delivery_variance_days) AS delivery_variance_days,
        MIN(is_on_time_delivery) AS is_on_time_order
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
      AND delivery_date IS NOT NULL
      AND promised_date IS NOT NULL
    GROUP BY order_id
)
SELECT
    COUNT(*) AS evaluated_delivered_orders,
    ROUND(AVG(days_to_ship), 2) AS avg_days_to_ship,
    ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
    MIN(delivery_days) AS min_delivery_days,
    MAX(delivery_days) AS max_delivery_days,
    SUM(CASE WHEN is_on_time_order = 1 THEN 1 ELSE 0 END) AS on_time_orders,
    SUM(CASE WHEN is_on_time_order = 0 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(100.0 * SUM(CASE WHEN is_on_time_order = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2) AS on_time_delivery_rate_pct,
    ROUND(AVG(CASE WHEN is_on_time_order = 0 THEN delivery_variance_days END), 2) AS avg_days_late_when_late
FROM order_delivery;

-- -----------------------------------------------------------------------------
-- 2. Monthly delivery performance trend (on-time vs. late)
-- -----------------------------------------------------------------------------
WITH order_delivery AS (
    SELECT
        order_id,
        order_year_month,
        MAX(delivery_days) AS delivery_days,
        MIN(is_on_time_delivery) AS is_on_time_order
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
      AND delivery_date IS NOT NULL
      AND promised_date IS NOT NULL
    GROUP BY order_id, order_year_month
)
SELECT
    order_year_month,
    COUNT(*) AS delivered_orders,
    ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
    SUM(CASE WHEN is_on_time_order = 0 THEN 1 ELSE 0 END) AS late_orders,
    ROUND(100.0 * SUM(CASE WHEN is_on_time_order = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(*), 0), 2) AS on_time_delivery_rate_pct
FROM order_delivery
GROUP BY order_year_month
ORDER BY order_year_month;

-- -----------------------------------------------------------------------------
-- 3. Warehouse performance scorecard (fulfillment, SLA, capacity, and returns)
--    Aggregates sales and returns separately before joining.
-- -----------------------------------------------------------------------------
WITH wh_sales AS (
    SELECT
        warehouse_id,
        COUNT(DISTINCT CASE WHEN is_completed_sale = 1 THEN order_id END) AS delivered_orders,
        COUNT(DISTINCT CASE WHEN is_cancelled = 1 THEN order_id END) AS cancelled_orders,
        COUNT(DISTINCT order_id) AS total_orders,
        SUM(CASE WHEN is_completed_sale = 1 THEN quantity ELSE 0 END) AS delivered_units,
        ROUND(AVG(CASE WHEN is_completed_sale = 1 AND delivery_days IS NOT NULL THEN delivery_days END), 2) AS avg_delivery_days,
        ROUND(
            100.0 * SUM(CASE WHEN is_completed_sale = 1 AND is_on_time_delivery = 1 THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN is_completed_sale = 1 AND is_on_time_delivery IS NOT NULL THEN 1 ELSE 0 END), 0),
            2
        ) AS on_time_line_rate_pct
    FROM vw_clean_sales
    GROUP BY warehouse_id
),
wh_returns AS (
    SELECT
        warehouse_id,
        COUNT(*) AS return_lines,
        SUM(returned_quantity) AS returned_units,
        ROUND(SUM(refund_amount_usd), 2) AS refund_amount_usd
    FROM fact_returns
    GROUP BY warehouse_id
)
SELECT
    w.warehouse_id,
    w.warehouse_name,
    m.country,
    w.capacity_units,
    ws.total_orders,
    ws.delivered_orders,
    ws.cancelled_orders,
    ROUND(100.0 * ws.cancelled_orders / NULLIF(ws.total_orders, 0), 2) AS cancel_rate_pct,
    ws.delivered_units,
    ws.avg_delivery_days,
    ws.on_time_line_rate_pct,
    COALESCE(wr.returned_units, 0) AS returned_units,
    ROUND(100.0 * COALESCE(wr.returned_units, 0) / NULLIF(ws.delivered_units, 0), 2) AS unit_return_rate_pct,
    COALESCE(wr.refund_amount_usd, 0) AS refund_amount_usd
FROM dim_warehouse w
INNER JOIN dim_market m
    ON w.market_id = m.market_id
LEFT JOIN wh_sales ws
    ON w.warehouse_id = ws.warehouse_id
LEFT JOIN wh_returns wr
    ON w.warehouse_id = wr.warehouse_id
ORDER BY on_time_line_rate_pct DESC, avg_delivery_days ASC;

-- -----------------------------------------------------------------------------
-- 4. Cancelled & pending order analysis (volume and potential lost revenue)
-- -----------------------------------------------------------------------------
SELECT
    order_year,
    order_status,
    COUNT(*) AS order_lines,
    COUNT(DISTINCT order_id) AS unique_orders,
    SUM(quantity) AS units,
    ROUND(SUM(net_revenue_usd), 2) AS order_value_usd
FROM vw_clean_sales
GROUP BY order_year, order_status
ORDER BY order_year, order_status;

-- Cancellation rate by market (country)
SELECT
    m.country,
    COUNT(DISTINCT order_id) AS total_orders,
    COUNT(DISTINCT CASE WHEN s.is_cancelled = 1 THEN s.order_id END) AS cancelled_orders,
    COUNT(DISTINCT CASE WHEN s.is_pending = 1 THEN s.order_id END) AS pending_orders,
    ROUND(
        100.0 * COUNT(DISTINCT CASE WHEN s.is_cancelled = 1 THEN s.order_id END)
        / NULLIF(COUNT(DISTINCT s.order_id), 0),
        2
    ) AS cancellation_rate_pct,
    ROUND(SUM(CASE WHEN s.is_cancelled = 1 THEN s.net_revenue_usd ELSE 0 END), 2) AS cancelled_order_value_usd
FROM vw_clean_sales s
INNER JOIN dim_market m
    ON s.market_id = m.market_id
GROUP BY m.country
ORDER BY cancellation_rate_pct DESC;

-- -----------------------------------------------------------------------------
-- 5. Overall return rates and refund summary
-- -----------------------------------------------------------------------------
WITH delivered_totals AS (
    SELECT
        COUNT(*) AS delivered_lines,
        COUNT(DISTINCT order_id) AS delivered_orders,
        SUM(quantity) AS delivered_units,
        ROUND(SUM(net_revenue_usd), 2) AS delivered_net_revenue_usd
    FROM vw_clean_sales
    WHERE is_completed_sale = 1
),
return_totals AS (
    SELECT
        COUNT(*) AS return_lines,
        COUNT(DISTINCT order_id) AS orders_with_returns,
        SUM(returned_quantity) AS returned_units,
        ROUND(SUM(refund_amount_usd), 2) AS total_refund_amount_usd
    FROM fact_returns
)
SELECT
    d.delivered_orders,
    r.orders_with_returns,
    ROUND(100.0 * r.orders_with_returns / NULLIF(d.delivered_orders, 0), 2) AS order_return_rate_pct,
    d.delivered_lines,
    r.return_lines,
    ROUND(100.0 * r.return_lines / NULLIF(d.delivered_lines, 0), 2) AS line_return_rate_pct,
    d.delivered_units,
    r.returned_units,
    ROUND(100.0 * r.returned_units / NULLIF(d.delivered_units, 0), 2) AS unit_return_rate_pct,
    d.delivered_net_revenue_usd,
    r.total_refund_amount_usd,
    ROUND(100.0 * r.total_refund_amount_usd / NULLIF(d.delivered_net_revenue_usd, 0), 2) AS refund_pct_of_net_revenue
FROM delivered_totals d
CROSS JOIN return_totals r;

-- -----------------------------------------------------------------------------
-- 6. Common return reasons & refund impact
-- -----------------------------------------------------------------------------
SELECT
    return_reason,
    COUNT(*) AS return_lines,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS share_of_returns_pct,
    SUM(returned_quantity) AS returned_units,
    ROUND(SUM(refund_amount_usd), 2) AS total_refund_usd,
    ROUND(100.0 * SUM(refund_amount_usd) / SUM(SUM(refund_amount_usd)) OVER (), 2) AS share_of_refunds_pct,
    ROUND(AVG(refund_amount_usd), 2) AS avg_refund_per_return_usd,
    SUM(CASE WHEN return_type = 'Full Line Return' THEN 1 ELSE 0 END) AS full_returns,
    SUM(CASE WHEN return_type = 'Partial Line Return' THEN 1 ELSE 0 END) AS partial_returns
FROM vw_clean_returns
GROUP BY return_reason
ORDER BY return_lines DESC;

-- -----------------------------------------------------------------------------
-- 7. Return rate comparison: On-Time vs. Late deliveries
--    Tests whether late deliveries experience higher return incidence.
-- -----------------------------------------------------------------------------
SELECT
    CASE
        WHEN s.is_on_time_delivery = 1 THEN 'On-Time Delivery'
        WHEN s.is_on_time_delivery = 0 THEN 'Late Delivery'
        ELSE 'Missing Date Info'
    END AS delivery_timeliness,
    COUNT(*) AS delivered_lines,
    COUNT(fr.return_id) AS returned_lines,
    ROUND(100.0 * COUNT(fr.return_id) / NULLIF(COUNT(*), 0), 2) AS line_return_rate_pct,
    ROUND(COALESCE(SUM(fr.refund_amount_usd), 0), 2) AS total_refund_usd
FROM vw_clean_sales s
LEFT JOIN fact_returns fr
    ON s.sales_id = fr.sales_id
WHERE s.is_completed_sale = 1
GROUP BY
    CASE
        WHEN s.is_on_time_delivery = 1 THEN 'On-Time Delivery'
        WHEN s.is_on_time_delivery = 0 THEN 'Late Delivery'
        ELSE 'Missing Date Info'
    END
ORDER BY line_return_rate_pct DESC;
