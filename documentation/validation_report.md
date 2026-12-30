[← Back to Project Overview](../README.md) · [Data Model](data_model_and_relationships.md) · [DAX Reference](dax_measures_reference.md) · [KPI Definitions](kpi_definitions.md)

# MetricRise — Validation & Quality Assurance Report

| Field | Value |
| --- | --- |
| **Validation Date** | 2026-12-29 |
| **Project Entry Point** | [`powerbi/projectpower.pbip`](../powerbi/projectpower.pbip) |
| **Machine-Readable Snapshot** | [`documentation/polish_validation.json`](polish_validation.json) |
| **Dataset Scope** | Synthetic (`ecommerce_portfolio`, `2023-01-01` to `2025-12-31`, USD) |

---

## 1. Dataset Integrity Validation (12 / 12 Tables Passed)

| Table | Expected Rows | Verified Rows | Status |
| --- | ---: | ---: | :---: |
| `dim_date` | 1,096 | 1,096 | PASS |
| `dim_market` | 5 | 5 | PASS |
| `dim_geography` | 50 | 50 | PASS |
| `dim_channels` | 8 | 8 | PASS |
| `dim_category` | 5 | 5 | PASS |
| `dim_warehouse` | 10 | 10 | PASS |
| `dim_customers` | 10,000 | 10,000 | PASS |
| `dim_products` | 1,000 | 1,000 | PASS |
| `fact_sales` | 100,000 | 100,000 | PASS |
| `fact_returns` | 8,350 | 8,350 | PASS |
| `fact_marketing` | 1,440 | 1,440 | PASS |
| `fact_targets` | 900 | 900 | PASS |

- **Unique Orders (`order_id`):** `45,000` — **PASS**
- **Date Range:** `2023-01-01` to `2025-12-31` — **PASS**
- **Foreign-Key Violations:** `0` — **PASS**
- **Missing Delivery Dates on Delivered Orders:** `0` — **PASS**
- **Legitimate NULL Delivery Dates:** `4,886` Cancelled lines + `821` Pending lines (preserved) — **PASS**

---

## 2. Independent Static & Data Reconciliation Checks

| Check | Result | Status |
| --- | --- | :---: |
| **Portable SQL Data Load** | Full synthetic dataset loaded into isolated SQLite (after stripping MySQL-specific `CREATE DATABASE`/`USE` statements); all 12 table counts matched, `0` FK violations | PASS |
| **Annual Customer Cohort Reconciliation** | `Active = New + Returning` and `Total Revenue = New Revenue + Returning Revenue` verified for 2023, 2024, and 2025 | PASS |
| **On-Time Delivery SLA Rate** | Independently recomputed via SQL: `16,359` on-time / `42,356` valid delivered orders = **`38.62%`** | PASS |
| **PBIR Report JSON & Visual Audit** | All JSON parsed cleanly; **`209`** visuals across 7 `1680×945` pages passed page-bound and direct field-reference checks (`0` errors) | PASS |
| **Semantic Model Inventory** | **`86`** DAX measures across 8 folders; **`23`** single-direction `*:1` relationships (`20` active, `3` inactive) | PASS |
| **Repository Hygiene & Credential Scan** | Zero obvious password assignments found in project files. Machine-local `.pbi/cache.abf` and `.pbi/localSettings.json` are excluded from Git via [`powerbi/.gitignore`](../powerbi/.gitignore) | PASS |

---

## 3. Scope Limitation & Final Manual Desktop Checks

> **Important:** Automated checks in this environment do **not** execute Power BI Desktop's interactive GUI, live DAX engine, MySQL runtime connection, or visual rendering engine.

Before sharing screenshots or publishing externally, complete these final checks in **Power BI Desktop** (see [Quick Start Guide](../START_HERE.md)):

1. Open [`powerbi/projectpower.pbip`](../powerbi/projectpower.pbip) and click **Refresh** using your local MySQL credentials (`localhost:3306 / ecommerce_portfolio`).
2. Inspect all **7 report pages** for visual layout, theme rendering, typography, and slicer cross-filtering.
3. Verify the **Product Intel** Top 10 revenue chart renders at most 10 nonblank ranked products, and confirm **Customer Intel** 2025 shows `7,493` active / `1,597` new / `5,896` returning with no extra filters.
4. Optionally export a standalone `.pbix` via **File → Save As**, and capture PNG screenshots of all 7 pages into `screenshots/` for [`README.md`](../README.md).
5. Run `git status` before pushing to GitHub to confirm no local `.pbi` cache or credential files are staged.
