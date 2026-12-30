[← Back to Project Overview](../README.md) · [Data Model](data_model_and_relationships.md) · [KPI Definitions](kpi_definitions.md) · [Validation Report](validation_report.md)

# MetricRise — DAX Measures Reference

All **86 DAX measures** are centralized in the dedicated **`_Measures`** table and organized across **8 numbered display folders** for intuitive self-service discovery.

## Governance Standards

- **Safe Division:** Every ratio uses `DIVIDE()` to avoid divide-by-zero errors.
- **Consistent Scope:** Realized revenue, customer purchase, and product performance measures filter explicitly to `fact_sales[order_status] = "Delivered"`.
- **Distinct Order Counts:** Order volumes always use `DISTINCTCOUNT(fact_sales[order_id])`, never row counts.
- **Consistent Formatting:** Currency, percentages, and integer counts are explicitly formatted in TMDL (`_Measures.tmdl`).

---

## Measure Catalog by Display Folder

| Display Folder | Count | Measures |
| --- | ---: | --- |
| `01. Financial` | 14 | `Gross Sales`, `Total Discounts`, `Average Discount %`, `Total Sales Revenue`, `Total COGS`, `Gross Profit`, `Gross Profit Margin %`, `Total Refunds`, `Net Merchandise Revenue`, `Shipping Revenue`, `Total Units Sold`, `Average Selling Price`, `Average Order Value`, `Revenue per Customer` |
| `02. Sales & Growth` | 17 | `Total Orders`, `Completed Orders`, `Cancelled Orders`, `Pending Orders`, `Cancellation Rate`, `Previous Month Revenue`, `Previous Year Revenue`, `Month-over-Month Growth %`, `Year-over-Year Growth %`, `Revenue YTD`, `Revenue MTD`, `Revenue QTD`, `Profit YTD`, `Rolling 3-Month Revenue`, `Rolling 12-Month Revenue`, `Cumulative Revenue`, `Recent Historical Revenue Baseline` |
| `03. Customer` | 15 | `Registered Customers`, `Active Customers`, `New Purchasing Customers`, `Returning Customers`, `Repeat Customers (2+ Orders)`, `Repeat Purchase Rate`, `Average Orders per Customer`, `Average Customer Revenue`, `Historical Customer Lifetime Revenue`, `Returning Customer Share`, `RFM Recency (Days)`, `RFM Frequency`, `RFM Monetary Value`, `New Customer Revenue`, `Returning Customer Revenue` |
| `04. Product` | 10 | `Products Sold`, `Product Revenue`, `Product Gross Profit`, `Product Profit Margin`, `Product Ranking`, `Category Revenue Share`, `Top 10 Product Revenue`, `Product Return Rate`, `Cumulative Product Revenue`, `Pareto Revenue Contribution` |
| `05. Marketing` | 11 | `Total Marketing Spend`, `Total Impressions`, `Total Clicks`, `Total Sessions`, `Click-Through Rate`, `Cost per Click`, `Cost per Thousand Impressions`, `Estimated Conversion Rate`, `Revenue-to-Marketing-Spend Ratio`, `Estimated Paid ROAS`, `Estimated Paid CAC` |
| `06. Operational` | 9 | `Total Returned Units`, `Returned Order Count`, `Unit Return Rate`, `Order Return Rate`, `Refund Rate`, `Average Delivery Time (Days)`, `Average Fulfillment Time (Days)`, `On-Time Delivery Rate`, `Late Delivery Rate` |
| `07. Targets & Variance` | 8 | `Revenue Target`, `Gross Profit Target`, `Revenue Variance`, `Profit Variance`, `Revenue Achievement %`, `Profit Achievement %`, `Remaining Revenue Target`, `Target Status` |
| `08. UI & Dynamic Titles` | 2 | `Selected Period Label`, `YoY Growth Subtitle` |
| **Total** | **86** | **All centralized in `_Measures`** |

---

## Methodological Disclosures

| Topic | Rule & Interpretation |
| --- | --- |
| **Realized Sales** | Financial, customer purchase, and product measures include only `order_status = "Delivered"`. Cancelled and pending orders are tracked separately under `02. Sales & Growth`. |
| **Gross Profit vs. Net Profit** | `Gross Profit = Total Sales Revenue − Total COGS` (before returns and operating expenses). Operating overhead and returned-inventory recovery costs are not present in this dataset, so this is **not** net profit. |
| **Refund Timing** | `Total Refunds` is attributed by `fact_returns[date_key]` (return date), matching standard period-based cash-refund reporting. |
| **Customer Observation Window** | `Historical Customer Lifetime Revenue` and `Repeat Purchase Rate` reflect the 3-year observed dataset (`2023-01-01` to `2025-12-31`), not full multi-year customer histories. |
| **New vs. Returning Customers** | First purchase date is derived globally from full sales history. `Returning Customers = Active Customers − New Purchasing Customers`, so counts and revenues always reconcile. |
| **Non-Causal Marketing Metrics** | `Estimated Conversion Rate`, `Estimated Paid ROAS`, and `Estimated Paid CAC` join monthly marketing tables with delivered sales on `(month, market, channel)`. Treat them as **directional ratios**, not causal multi-touch attribution. |
| **Order-Level Delivery SLAs** | `Average Delivery Time (Days)`, `Average Fulfillment Time (Days)`, and `On-Time Delivery Rate` summarize to `order_id` grain before averaging so multi-line orders are never over-weighted. |
| **Top 10 Products** | `Top 10 Product Revenue` intersects its ranked set with active visual context and applies a deterministic product-name tiebreaker. |
