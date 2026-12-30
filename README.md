# MetricRise — End-to-End E-Commerce Analytics & BI Portfolio

![MySQL 8.0+](https://img.shields.io/badge/Database-MySQL%208.0%2B-4479A1?logo=mysql&logoColor=white)
![Power BI](https://img.shields.io/badge/BI-Power%20BI%20(PBIP%20%2F%20TMDL)-F2C811?logo=powerbi&logoColor=black)
![DAX](https://img.shields.io/badge/Measures-86%20DAX%20KPIs-0078D4)
![Status](https://img.shields.io/badge/Status-Portfolio%20Ready-2DD4BF)

An end-to-end business intelligence and analytics case study analyzing three years of multi-market e-commerce operations (**2023–2025**) using **MySQL 8.0+**, **DAX / TMDL**, and **Microsoft Power BI**.

> **Synthetic Data Disclosure:** This portfolio project uses a fabricated, synthetic e-commerce dataset (`ecommerce_portfolio`, seed `20261228`, all monetary values in **USD**). No real customer records, transactions, or proprietary company data are included.

**Quick Navigation:** [Quick Start Guide](START_HERE.md) · [KPI Definitions](documentation/kpi_definitions.md) · [Data Model](documentation/data_model_and_relationships.md) · [DAX Reference](documentation/dax_measures_reference.md) · [Validation Report](documentation/validation_report.md) · [Release Notes](POLISH_CHANGELOG.md)

---

## Executive Summary

MetricRise operates across **5 countries** (USA, UK, Germany, Canada, France), **50 cities**, **10 fulfillment warehouses**, **8 marketing channels**, and **5 product categories** comprising **1,000 SKUs**. This repository delivers both:

1. **A reproducible SQL Analytics Layer** — 11 structured, non-destructive MySQL scripts covering validation, cleaning views, exploratory analysis, customer/product/marketing/operations deep dives, target variance, and Power BI-ready views.
2. **An Enterprise Power BI Semantic Model & Report** — an editable **PBIP** project (`PBIR v4.0` + `TMDL`) featuring an ambiguity-free fact constellation schema, **23 relationships**, **86 DAX measures** across 8 display folders, a custom dark theme, and **7 widescreen (`1680×945`) dashboard pages**.

### Headline KPIs (2023–2025, Delivered Orders)

| Revenue | Gross Profit | Gross Margin | Completed Orders | Repeat Rate | On-Time Delivery | Revenue vs. Target |
| :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **$14.88M** | **$6.30M** | **42.36%** | **42,401** | **87.78%** | **38.62%** | **94.04%** |

*Net merchandise revenue after `$1.09M` in refunds is **$13.80M**. All metrics are denominated in USD.*

---

## Key Business Insights & Strategic Recommendations

### 1. Order Growth vs. Margin Compression (2023–2025)
- Revenue grew **+16.47% YoY** in 2024 (`$4.52M` → `$5.26M`) but dipped **-3.14% YoY** in 2025 (`$5.10M`) even as delivered orders increased **+7.71%** (`14,360` → `15,467`).
- Gross profit margin compressed from **44.60%** (2023) to **39.82%** (2025).
- **Recommendation:** Audit 2025 discounting policies, average order value (AOV) shifts, and category mix to restore margin discipline while sustaining order volume.

### 2. Customer Acquisition & Retention Dynamics
- `9,017` of `10,000` registered customers completed at least one order; `7,915` placed 2+ orders (**87.78%** observed 3-year repeat rate, `4.70` average orders per active customer).
- Returning customers increasingly drive top-line revenue while new customer acquisition has decelerated year over year:

| Year | Active Customers | New Customers | Returning Customers | New Revenue | Returning Revenue | Total Revenue |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **2023** | 5,427 | 5,427 | 0 | $4,520,278 | $0 | $4,520,278 |
| **2024** | 6,467 | 1,993 | 4,474 | $1,432,607 | $3,832,289 | $5,264,896 |
| **2025** | 7,493 | 1,597 | 5,896 | $970,945 | $4,128,526 | $5,099,471 |

- **Recommendation:** Separate acquisition campaigns from lifecycle retention programs; track cohort payback and re-test acquisition offers for high-LTV markets.

### 3. Fulfillment SLA & Refund Drivers
- Average fulfillment time is **1.50 days** and average delivery time is **6.54 days**, yet **On-Time Delivery Rate is only 38.62%** (`16,359` on-time out of `42,356` delivered orders with both dates; `61.38%` late).
- **Wrong item** (`$186.6K`) and **Late delivery** (`$185.7K`) are the top two refund drivers inside `$1.09M` total refunds (**7.30%** of delivered revenue).
- **Recommendation:** Prioritize pick-pack accuracy controls and carrier SLA renegotiations at underperforming warehouses; measure refund rate reduction over a 90-day pilot.

### 4. Market, Category & Marketing Concentration
- **Geographic Leaders:** USA (`$6.43M`, `43.2%`), UK (`$3.31M`), Germany (`$2.20M`), Canada (`$1.79M`), France (`$1.15M`).
- **Category Leader:** Electronics generates `$6.42M` (**43.2%** of revenue).
- **Marketing Efficiency:** `$1.18M` total spend drove `64.3M` impressions and `2.91M` clicks (`4.53%` CTR, `$0.41` CPC). **Paid Search** leads paid channels (`$3.68M` revenue, `8.08×` channel-associated revenue/spend ratio — directional, not causal attribution).
- **Target Performance:** Revenue achieved **94.04%** of the `$15.83M` target (`-$943K` gap), while Gross Profit achieved **156.60%** of the `$4.03M` target (`+$2.28M` ahead).

---

## Power BI Report Deliverables

Editable **PBIP** project at [`powerbi/projectpower.pbip`](powerbi/projectpower.pbip) with reusable dark enterprise theme [`powerbi/MetricRiseTheme.json`](powerbi/MetricRiseTheme.json).

| # | Report Page | Analytical Focus |
| :-: | --- | --- |
| 1 | **Executive Overview** | High-level KPI strip, revenue & margin trends, market and category mix |
| 2 | **Sales & Financial** | Gross-to-net revenue bridge, MoM/YoY growth, discounts, seasonality, profit margins |
| 3 | **Customer Intel** | Active vs. new vs. returning customers, repeat rate, RFM segments, loyalty tiers |
| 4 | **Product Intel** | Top 10 products, category margins, Pareto concentration, return-prone SKUs |
| 5 | **Marketing Intel** | Spend, CTR, CPC, CPM, channel-associated ROAS & CAC (month × market × channel grain) |
| 6 | **Operational Intel** | On-time delivery SLA, fulfillment lead times, warehouse performance, cancellations & refunds |
| 7 | **Targets & Trends** | Historical actual vs. target revenue & gross profit, variance tracking, rolling totals |

> **Verification Note:** All 12 data tables, foreign keys, 209 report visual JSON definitions, bounds, and direct model field references have been statically verified (see [Validation Report](documentation/validation_report.md)). Final live MySQL refresh and visual rendering in **Power BI Desktop** remain a manual step prior to screenshot export.

### Dashboard Screenshots *(Pending Final Desktop Export)*
> Capture and save PNG exports of the 7 refreshed report pages to a `screenshots/` folder to embed them here.

---

## Database & Semantic Model Architecture

The schema follows an ambiguity-free **fact constellation (galaxy schema)** with 4 fact tables sharing conformed dimensions. All Power BI relationships are strictly **many-to-one (`*:1`)**, **single-direction**, with **zero fact-to-fact joins**.

```mermaid
flowchart LR
    D["dim_date"] --> FS["fact_sales"]
    C["dim_customers"] --> FS
    P["dim_products"] --> FS
    G["dim_geography"] --> FS
    CH["dim_channels"] --> FS
    W["dim_warehouse"] --> FS

    P --> CAT["dim_category"]
    G --> M["dim_market"]

    D --> FR["fact_returns"]
    C --> FR
    P --> FR
    G --> FR
    CH --> FR
    W --> FR

    D --> FM["fact_marketing"]
    M --> FM
    CH --> FM

    D --> FT["fact_targets"]
    M --> FT
    CAT --> FT
```

| Table | Type | Grain | Row Count |
| --- | --- | --- | ---: |
| `dim_date` | Dimension | 1 calendar day (`2023-01-01` to `2025-12-31`) | 1,096 |
| `dim_market` | Dimension | 1 country / market | 5 |
| `dim_geography` | Dimension | 1 city | 50 |
| `dim_channels` | Dimension | 1 acquisition / sales channel | 8 |
| `dim_category` | Dimension | 1 product category | 5 |
| `dim_warehouse` | Dimension | 1 fulfillment warehouse | 10 |
| `dim_customers` | Dimension | 1 customer | 10,000 |
| `dim_products` | Dimension | 1 product SKU | 1,000 |
| `fact_sales` | Fact | 1 order line (`order_id` repeats across lines) | 100,000 |
| `fact_returns` | Fact | 1 return record per eligible sales line | 8,350 |
| `fact_marketing` | Fact | `month_date_key` × `market_id` × `channel_id` | 1,440 |
| `fact_targets` | Fact | `month_date_key` × `market_id` × `category_id` | 900 |

**Volume & Status Breakdown:**
- **Unique Orders (`order_id`):** `45,000` (`42,401` Delivered / `94,293` lines · `2,210` Cancelled / `4,886` lines · `389` Pending / `821` lines)
- **Payment Methods:** PayPal, Credit Card, Bank Transfer, Debit Card, Digital Wallet
- **Return Reasons:** Late delivery, Wrong item, Wrong size, Not as described, Damaged, Changed mind

---

## SQL Analytical Pipeline

| Script | Focus Area | Key Techniques |
| --- | --- | --- |
| [`01_business_understanding.sql`](sql/01_business_understanding.sql) | Schema inventory, operating period, entity scale, grain & FK mapping | `information_schema`, `UNION ALL`, window shares |
| [`02_data_validation.sql`](sql/02_data_validation.sql) | Row counts, PK/unique checks, NULL audit, range & integrity checks | CTEs, anti-joins (`LEFT JOIN ... IS NULL`), date logic |
| [`03_data_cleaning.sql`](sql/03_data_cleaning.sql) | Non-destructive views (`vw_clean_sales`, `vw_clean_customers`, `vw_clean_returns`, `vw_sales_lifecycle_exceptions`) | `CREATE OR REPLACE VIEW`, `TRIM`, `COALESCE`, quality flags |
| [`04_exploratory_analysis.sql`](sql/04_exploratory_analysis.sql) | Executive KPIs, yearly/monthly trends, country × category mix, payment methods | CTEs, conditional sums, window shares |
| [`05_sales_analysis.sql`](sql/05_sales_analysis.sql) | MoM/YoY growth, YTD & cumulative totals, seasonality, discount bands, city mix | `LAG()`, running `SUM() OVER`, `RANK()` |
| [`06_customer_analysis.sql`](sql/06_customer_analysis.sql) | Active/repeat rates, new vs. returning, RFM, 3-year LTV, cohorts, loyalty tiers | `NTILE(5)`, `TIMESTAMPDIFF()`, max-date reference |
| [`07_product_analysis.sql`](sql/07_product_analysis.sql) | Top/bottom SKUs, category margins, Pareto ABC, return rates, loss-makers | `DENSE_RANK()`, cumulative Pareto, pre-aggregated joins |
| [`08_marketing_analysis.sql`](sql/08_marketing_analysis.sql) | Spend, CPC, ROAS, estimated CVR/CAC without duplicating monthly spend | Pre-aggregated CTEs aligned on `(month, market, channel)` |
| [`09_operational_analysis.sql`](sql/09_operational_analysis.sql) | Delivery SLA, on-time rate, warehouse scorecard, cancellations & refunds | Order-level CTEs, separate return aggregation |
| [`10_target_analysis.sql`](sql/10_target_analysis.sql) | Actual vs. target revenue & gross profit, variance, achievement % | Pre-aggregated CTEs aligned on `(month, market, category)` |
| [`11_powerbi_preparation.sql`](sql/11_powerbi_preparation.sql) | Star-schema views (`vw_pbi_*`), relationship map, ambiguity & DAX notes | Non-destructive reporting views |

---

## Financial Metric Definitions

All SQL scripts and DAX measures enforce identical financial logic (see full dictionary in [KPI Definitions](documentation/kpi_definitions.md)):

- **Realized Sales:** `order_status = 'Delivered'` (cancelled and pending orders are retained for operational reporting).
- **Order Count:** `COUNT(DISTINCT order_id)` / `DISTINCTCOUNT(order_id)` (never row count).
- **Gross Sales:** `quantity * unit_price_usd`
- **Net Revenue (`Total Sales Revenue`):** `quantity * unit_price_usd * (1 - discount_pct / 100.0)` *(excludes shipping and refunds)*
- **COGS:** `quantity * unit_cost_usd`
- **Gross Profit:** `net_revenue_usd - cogs_usd` *(before returns and operating expenses)*
- **Net Merchandise Revenue:** `Total Sales Revenue - Total Refunds`

---

## Repository Structure

```text
MetricRise-Ecommerce-Analytics/
├── data/
│   └── MetricRise_Ecommerce_Dataset.sql        # Synthetic MySQL 8.0+ database loader
├── sql/
│   ├── 01_business_understanding.sql
│   ├── 02_data_validation.sql
│   ├── 03_data_cleaning.sql
│   ├── 04_exploratory_analysis.sql
│   ├── 05_sales_analysis.sql
│   ├── 06_customer_analysis.sql
│   ├── 07_product_analysis.sql
│   ├── 08_marketing_analysis.sql
│   ├── 09_operational_analysis.sql
│   ├── 10_target_analysis.sql
│   ├── 11_powerbi_preparation.sql
│   └── archive/
│       └── 01_data_validation_original.sql     # Preserved initial exploration script
├── powerbi/
│   ├── .gitignore                              # Excludes machine-local .pbi cache/settings
│   ├── MetricRiseTheme.json                    # Reusable dark enterprise theme
│   ├── projectpower.pbip                       # Editable Power BI Project entry point
│   ├── projectpower.Report/                    # PBIR v4.0 report (7 pages, 209 visuals)
│   └── projectpower.SemanticModel/             # TMDL model (12 tables, 23 rels, 86 DAX measures)
├── documentation/
│   ├── data_model_and_relationships.md
│   ├── dax_measures_reference.md
│   ├── development_plan.md
│   ├── kpi_definitions.md
│   ├── polish_validation.json                  # Machine-readable verification snapshot
│   └── validation_report.md
├── POLISH_CHANGELOG.md                         # Release notes & analytical hardening summary
├── START_HERE.md                               # Quick start & reproduction guide
└── README.md
```

---

## Technology Stack

- **Database:** MySQL 8.0+ (`ecommerce_portfolio`)
- **SQL Tooling:** MySQL Workbench / CLI
- **BI & Visualization:** Microsoft Power BI Desktop (`PBIP` / `PBIR v4.0` / `TMDL`), DAX, Power Query (M)
- **Version Control:** Git & GitHub
