# Release Notes & Changelog

Summary of analytical hardening, semantic model refinements, presentation improvements, and verification checks applied to **MetricRise E-Commerce Analytics**.

> **Scope Note:** All data is synthetic (`ecommerce_portfolio`, seed `20261228`). No live database rows were modified.

---

## Analytical & Semantic Model Improvements

- **New vs. Returning Customer Attribution:** Derived each customer's first observed delivered purchase date across full history (`2023–2025`), comparing that exact key against the selected date range. `Returning Customers = Active Customers − New Purchasing Customers`, ensuring complete reconciliation. First-purchase status is global to the dataset rather than scoped to a single product, market, or channel.
- **Customer Revenue Split:** `New Customer Revenue` reflects delivered revenue from newly acquired customers in the selected period; `Returning Customer Revenue` accounts for the remainder.
- **RFM Recency Calculation:** Anchored recency to the actual maximum delivered sales date key up to the end of the selected period, removing date filtering solely for lookback while preserving all other customer and report filters. Frequency and Monetary remain selected-period measures.
- **Retention Terminology Precision:** Renamed the returning-share measure to **`Returning Customer Share`** to avoid conflating it with cohort retention. `Repeat Purchase Rate` explicitly measures customers with `2+` delivered orders within the active selection.
- **Marketing Granularity Safeguards:** Because `fact_marketing` is stored at the `month × market × channel` grain (no category key), removed the category slicer from the **Marketing Intel** page and guarded spend-based ratios against category/product filters. Marketing ratios are documented as directional, channel-associated estimates rather than causal attribution.
- **Top 10 Product Ranking:** Connected the product revenue bar chart to the **`Top 10 Product Revenue`** measure, intersecting the ranked set with active visual context and adding a deterministic product-name tiebreaker.
- **Targets & Trends Labeling:** Clarified that historical rolling totals and actual-vs-target views represent historical performance tracking (**Targets & Trends**), not predictive forecasting. Renamed the historical baseline measure accordingly (`Recent Historical Revenue Baseline`).
- **SQL Verification Query Fix:** Repaired the incomplete `dim_geography` row-count verification query in the dataset loader without altering any underlying data rows.
- **On-Time Delivery Alignment:** Standardized documentation and KPI benchmarks to **`38.62%`** (`16,359` on-time out of `42,356` delivered orders with both promised and actual delivery dates).

---

## Presentation & UX Enhancements

- Preserved the dark enterprise palette (`#0B1220` canvas, `#111C2E` header/nav, `#19263B` cards, `#2DD4BF` teal primary, `#60A5FA` blue secondary), 7 widescreen (`1680×945`) pages, major chart placements, and navigation identifiers.
- Enlarged KPI values, labels, section/visual titles, and navigation typography for executive readability.
- Added explicit synthetic case-study labeling across report headers.
- Removed the mismatched category slicer on **Marketing Intel** and realigned the remaining Year and Country slicers.
- Renamed unranked RFM detail tables and historical trend titles for precision.
- Configured [`powerbi/.gitignore`](powerbi/.gitignore) to exclude machine-local `.pbi/cache.abf` and `.pbi/localSettings.json` files from version control.

---

## Verification Summary

- All **12** data table row counts matched expected totals with **0 foreign-key violations** in an isolated portable SQLite validation load (see [`documentation/polish_validation.json`](documentation/polish_validation.json)).
- Annual customer cohort reconciliation and delivery SLA rates were independently recomputed via SQL.
- All report JSON files parsed cleanly; **209** visuals across 7 pages passed page-bound and direct field-reference checks.
- Live **Power BI Desktop** DAX execution, MySQL runtime refresh, and interactive visual rendering remain manual final verification steps — see [Quick Start Guide](START_HERE.md) and [Validation Report](documentation/validation_report.md).
