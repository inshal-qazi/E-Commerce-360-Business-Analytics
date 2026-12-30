[← Back to Project Overview](../README.md) · [Data Model](data_model_and_relationships.md) · [DAX Reference](dax_measures_reference.md) · [Validation Report](validation_report.md)

# MetricRise — Architecture & Implementation Summary

This document summarizes the engineering transition from an auto-generated Power BI semantic model to a production-style, portfolio-ready **PBIP / TMDL** BI solution.

---

## 1. Initial Audit Findings (Pre-Engineering)

During the initial assessment of `powerbi/projectpower.pbip` (PBIR v4.0, PBISM v4.2, Power BI Desktop `2.161.851.0`):

1. **Inactive Core Relationships:** All `fact_sales` relationships to conformed dimensions (`dim_date`, `dim_customers`, `dim_products`, `dim_geography`, `dim_channels`, `dim_warehouse`) were inactive (`isActive: false`).
2. **Bidirectional Fact-to-Fact Join:** Auto-detection created a bidirectional 1:1 relationship between `fact_returns.sales_id` and `fact_sales.sales_id`.
3. **Auto Date/Time Bloat:** `__PBI_TimeIntelligenceEnabled = 1` generated `3` hidden `LocalDateTable_*` tables and `1` `DateTableTemplate_*` table.
4. **Raw Schema Naming:** Table names carried the database schema prefix (`ecommerce_portfolio `).
5. **Suboptimal Column Metadata:** Identifier and foreign key columns defaulted to `summarizeBy: sum`; currency fields lacked explicit decimal/currency formatting.
6. **Missing Semantic Layer:** No centralized `_Measures` table or DAX KPI library existed.
7. **Blank Report Canvas:** The initial report contained a single empty `1920×1080` page.

---

## 2. Delivered Architecture

### Semantic Model (`powerbi/projectpower.SemanticModel`)
- **Clean Star-Constellation Naming:** 12 tables matching the MySQL source schema + 1 dedicated `_Measures` table.
- **Official Date Table:** Auto Date/Time disabled; `dim_date` marked as the official Date Table (`calendar_date`).
- **23 Ambiguity-Free Relationships:** Strictly **many-to-one (`*:1`)**, **single-direction** cross-filtering (`20` active, `3` inactive role-playing dates on `fact_sales`). Zero fact-to-fact joins and zero duplicate active filter paths.
- **86 Formatted DAX Measures:** Organized across 8 display folders, aligned identically with the SQL logic in [`sql/03_data_cleaning.sql`](../sql/03_data_cleaning.sql).
- **Zero Stored Credentials:** Safe M connection using `MySQL.Database("localhost:3306", "ecommerce_portfolio", [ReturnSingleDatabase=true])`.

### Report Layer (`powerbi/projectpower.Report`)
- **Custom Dark Enterprise Theme:** [`powerbi/MetricRiseTheme.json`](../powerbi/MetricRiseTheme.json) (`#0B1220` canvas, `#111C2E` header/nav, `#19263B` cards, `#2DD4BF` teal primary, `#60A5FA` blue secondary).
- **7 Widescreen (`1680×945`) Pages (209 Visuals):**
  1. **Executive Overview**
  2. **Sales & Financial**
  3. **Customer Intel**
  4. **Product Intel**
  5. **Marketing Intel**
  6. **Operational Intel**
  7. **Targets & Trends**
- **Consistent Navigation:** Persistent top header bar with MetricRise branding, page navigation buttons, and grain-appropriate slicers.

### SQL & Version Control
- **Preserved SQL Pipeline:** All 11 scripts (`01_business_understanding.sql` through `11_powerbi_preparation.sql`) plus `sql/archive/01_data_validation_original.sql`.
- **Clean Repository Hygiene:** [`powerbi/.gitignore`](../powerbi/.gitignore) excludes machine-local `.pbi/cache.abf` and `.pbi/localSettings.json` files.

---

## 3. Remaining Release Step

- Perform a live **Power BI Desktop** refresh against local MySQL, verify interactive cross-filtering and Top 10 rendering, and export the 7 dashboard screenshots to `screenshots/` (see [Quick Start Guide](../START_HERE.md)).
