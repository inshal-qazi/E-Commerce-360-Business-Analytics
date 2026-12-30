# Quick Start & Reproduction Guide

Follow these steps to reproduce the **MetricRise E-Commerce Analytics** database, SQL pipeline, and Power BI report locally.

> **Synthetic Data Notice:** This repository uses fabricated data (`ecommerce_portfolio`, seed `20261228`). No real customer or company records are included.

---

## Prerequisites

- **MySQL 8.0+** (running locally on `localhost:3306`)
- **MySQL Workbench** or the `mysql` CLI
- **Microsoft Power BI Desktop** (latest release with PBIP / TMDL support)

---

## Step 1 — Load the Database *(Fresh Instance Only)*

If the `ecommerce_portfolio` schema does **not** already exist in your MySQL instance, import the synthetic dataset loader:

```sql
SOURCE /path/to/MetricRise-Ecommerce-Analytics/data/MetricRise_Ecommerce_Dataset.sql;
```

> If `ecommerce_portfolio` is already loaded, skip this step so you do not overwrite existing tables.

---

## Step 2 — Run the SQL Analytics Pipeline

Execute the scripts inside `sql/` in numerical order (`01` through `11`):

1. `01_business_understanding.sql` — Inspect schema, grain, and operating period.
2. `02_data_validation.sql` — Validate row counts, keys, NULLs, and integrity.
3. **`03_data_cleaning.sql`** — **Required before scripts `04`–`11`.** Creates the non-destructive cleaning views (`vw_clean_sales`, `vw_clean_customers`, `vw_clean_returns`, `vw_sales_lifecycle_exceptions`).
4. `04`–`10` — Exploratory, sales, customer, product, marketing, operational, and target variance analyses.
5. `11_powerbi_preparation.sql` — Creates `vw_pbi_*` reporting views and relationship documentation.

---

## Step 3 — Open & Refresh Power BI Desktop

1. Open [`powerbi/projectpower.pbip`](powerbi/projectpower.pbip) in **Power BI Desktop**.
2. When prompted, enter **your own local MySQL credentials** for `localhost:3306` / `ecommerce_portfolio`. Credentials are never stored inside the repository files.
3. Click **Refresh** to populate the 12 tables and 86 DAX measures. *(Machine-local `.pbi/cache.abf` and `.pbi/localSettings.json` files are excluded from version control via [`powerbi/.gitignore`](powerbi/.gitignore), so a first refresh is expected on a new machine.)*

---

## Step 4 — Verify Key Benchmark Numbers

After refreshing, confirm the following reference checks across the report:

| Page / Scope | Metric | Expected Value |
| --- | --- | ---: |
| **All Years (2023–2025)** | Total Sales Revenue (Delivered) | `$14,884,645.56` |
| **All Years (2023–2025)** | Gross Profit / Margin | `$6,304,844.04` (`42.36%`) |
| **All Years (2023–2025)** | On-Time Delivery Rate | `38.62%` (`16,359 / 42,356` valid orders) |
| **2025 — Customer Intel** *(no extra filters)* | Active / New / Returning Customers | `7,493` / `1,597` / `5,896` |
| **Marketing Intel** | Supported Slicers | Year & Country *(category omitted to match fact grain)* |
| **Product Intel** | Top 10 Revenue Chart | At most 10 nonblank ranked products |
| **Targets & Trends** | Scope | Historical actual vs. target & rolling totals *(not a forecast)* |

---

## Step 5 — Optional Export & Screenshots

- Review typography, KPI cards, navigation buttons, and cross-filtering across all 7 report pages.
- Optionally save a standalone `.pbix` copy via **File → Save As**.
- Export screenshots to a `screenshots/` directory and embed them in [`README.md`](README.md).

For full verification details and release history, see [Validation Report](documentation/validation_report.md) and [Release Notes](POLISH_CHANGELOG.md).
