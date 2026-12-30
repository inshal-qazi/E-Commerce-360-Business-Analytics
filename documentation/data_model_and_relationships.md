[← Back to Project Overview](../README.md) · [KPI Definitions](kpi_definitions.md) · [DAX Reference](dax_measures_reference.md) · [Validation Report](validation_report.md)

# MetricRise — Data Model & Relationship Architecture

## Architecture: Ambiguity-Free Fact Constellation

The Power BI semantic model (`powerbi/projectpower.SemanticModel`) implements a **fact constellation (galaxy schema)** comprising **12 imported MySQL tables** and **1 dedicated `_Measures` table**.

| Property | Configuration |
| --- | --- |
| **Storage Mode** | Import (`MySQL.Database("localhost:3306", "ecommerce_portfolio", [ReturnSingleDatabase=true])`) — zero stored credentials |
| **Auto Date/Time** | Disabled (`__PBI_TimeIntelligenceEnabled = 0`); all auto-generated `LocalDateTable_*` and `DateTableTemplate_*` tables removed |
| **Official Date Table** | `dim_date` (`dataCategory: Time`, primary key `calendar_date`) |
| **Cardinality & Filtering** | Strictly **Many-to-One (`*:1`)**, **Single-direction** cross-filtering on all 23 relationships |
| **Fact-to-Fact Joins** | **None** — eliminates circular/ambiguous propagation between `fact_sales` and `fact_returns` |

---

## Relationship Diagram

Solid arrows denote **active** relationships; dashed arrows denote **inactive** role-playing date relationships activated on demand via `USERELATIONSHIP()`.

```mermaid
flowchart LR
    D["dim_date"] --> FS["fact_sales"]
    D -. "ship / promised / delivery" .-> FS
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

---

## Relationship Matrix (23 Total: 20 Active, 3 Inactive)

| # | From (Many) | To (One) | Status | Filter Direction | Purpose |
| :-: | --- | --- | --- | --- | --- |
| 1 | `fact_sales[date_key]` | `dim_date[date_key]` | **Active** | Single | Order date |
| 2 | `fact_sales[ship_date_key]` | `dim_date[date_key]` | Inactive | Single | Role-playing ship date (`USERELATIONSHIP`) |
| 3 | `fact_sales[promised_date_key]` | `dim_date[date_key]` | Inactive | Single | Role-playing promised date |
| 4 | `fact_sales[delivery_date_key]` | `dim_date[date_key]` | Inactive | Single | Role-playing delivery date |
| 5 | `fact_returns[date_key]` | `dim_date[date_key]` | **Active** | Single | Return date |
| 6 | `fact_marketing[month_date_key]` | `dim_date[date_key]` | **Active** | Single | Reporting month |
| 7 | `fact_targets[month_date_key]` | `dim_date[date_key]` | **Active** | Single | Target month |
| 8 | `fact_sales[customer_id]` | `dim_customers[customer_id]` | **Active** | Single | Sales by customer |
| 9 | `fact_returns[customer_id]` | `dim_customers[customer_id]` | **Active** | Single | Returns by customer |
| 10 | `dim_products[category_id]` | `dim_category[category_id]` | **Active** | Single | Product → Category hierarchy |
| 11 | `fact_sales[product_id]` | `dim_products[product_id]` | **Active** | Single | Sales by SKU |
| 12 | `fact_returns[product_id]` | `dim_products[product_id]` | **Active** | Single | Returns by SKU |
| 13 | `fact_targets[category_id]` | `dim_category[category_id]` | **Active** | Single | Target by category |
| 14 | `dim_geography[market_id]` | `dim_market[market_id]` | **Active** | Single | City → Country hierarchy |
| 15 | `fact_sales[geography_id]` | `dim_geography[geography_id]` | **Active** | Single | Sales by city / country |
| 16 | `fact_returns[geography_id]` | `dim_geography[geography_id]` | **Active** | Single | Returns by city / country |
| 17 | `fact_marketing[market_id]` | `dim_market[market_id]` | **Active** | Single | Marketing by country |
| 18 | `fact_targets[market_id]` | `dim_market[market_id]` | **Active** | Single | Target by country |
| 19 | `fact_sales[channel_id]` | `dim_channels[channel_id]` | **Active** | Single | Sales by channel |
| 20 | `fact_returns[channel_id]` | `dim_channels[channel_id]` | **Active** | Single | Returns by channel |
| 21 | `fact_marketing[channel_id]` | `dim_channels[channel_id]` | **Active** | Single | Marketing by channel |
| 22 | `fact_sales[warehouse_id]` | `dim_warehouse[warehouse_id]` | **Active** | Single | Sales by warehouse |
| 23 | `fact_returns[warehouse_id]` | `dim_warehouse[warehouse_id]` | **Active** | Single | Returns by warehouse |

---

## Ambiguity Prevention Design

To guarantee **exactly one active filter path** from every dimension to every supported fact table:

- **`dim_customers → dim_geography`** and **`dim_customers → dim_channels`** are intentionally omitted so geography and channel filters flow directly to facts rather than through customer attributes.
- **`dim_warehouse → dim_market`** is intentionally omitted so `dim_market` filters `fact_sales` and `fact_returns` strictly through `dim_geography`.
- **No `fact_returns ↔ fact_sales` join** ensures returns are analyzed by their own return date (`fact_returns[date_key]`) without introducing bidirectional ambiguity.

---

## Granularity Safeguards

| Fact Table | Grain | Modeling & Slicer Rule |
| --- | --- | --- |
| `fact_sales` | 1 order line (`100,000` rows) | Retains `Delivered` (`94,293`), `Cancelled` (`4,886`), and `Pending` (`821`); financial measures filter explicitly to `order_status = "Delivered"`. |
| `fact_returns` | 1 return record (`8,350` rows) | Reported by return date (`fact_returns[date_key]`) for period cash-refund consistency. |
| `fact_marketing` | `month × market × channel` (`1,440` rows) | Do not slice by category, SKU, city, or day. Category slicer is removed from **Marketing Intel** and ratios are guarded in DAX. |
| `fact_targets` | `month × market × category` (`900` rows) | Do not imply SKU-level, channel-level, or daily targets. |
