[← Back to Project Overview](../README.md) · [Data Model](data_model_and_relationships.md) · [DAX Reference](dax_measures_reference.md) · [Validation Report](validation_report.md)

# MetricRise — Business KPI Definitions & Verified Baselines

All financial values are denominated in **USD** and verified against the synthetic `MetricRise_Ecommerce_Dataset.sql` dataset (`2023-01-01` to `2025-12-31`, `ecommerce_portfolio`, seed `20261228`).

---

## 1. Core Financial KPIs (Delivered Orders Only)

| KPI | Formula / Definition | Verified 2023–2025 Total |
| --- | --- | ---: |
| **Gross Sales** | `SUM(quantity × unit_price_usd)` before discounts | `$16,464,671.05` |
| **Total Discounts** | `SUM(quantity × unit_price_usd × discount_pct / 100)` | `$1,580,025.49` |
| **Total Sales Revenue** | `Gross Sales − Total Discounts` *(excl. shipping & refunds)* | `$14,884,645.56` |
| **Total COGS** | `SUM(quantity × unit_cost_usd)` | `$8,579,801.52` |
| **Gross Profit** | `Total Sales Revenue − Total COGS` *(before returns & OpEx)* | `$6,304,844.04` |
| **Gross Profit Margin %** | `DIVIDE(Gross Profit, Total Sales Revenue)` | `42.36%` |
| **Total Refunds** | `SUM(fact_returns[refund_amount_usd])` by return date | `$1,086,138.82` |
| **Net Merchandise Revenue** | `Total Sales Revenue − Total Refunds` | `$13,798,506.74` |
| **Shipping Revenue** | `SUM(shipping_fee_usd)` on delivered orders *(tracked separately)* | `$148,318.24` |
| **Total Units Sold** | `SUM(quantity)` on delivered orders | `140,626` |

---

## 2. Annual Customer Cohort & Revenue Breakdown

First-purchase status is calculated globally across full sales history (`2023–2025`). `Returning Customers = Active − New`, and `New Revenue + Returning Revenue = Total Delivered Revenue`.

| Year | Active Customers | New Customers | Returning Customers | Repeat in Year (2+ Orders) | New Revenue | Returning Revenue | Total Revenue |
| :---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **2023** | 5,427 | 5,427 | 0 | 3,563 | $4,520,278.17 | $0.00 | $4,520,278.17 |
| **2024** | 6,467 | 1,993 | 4,474 | 4,057 | $1,432,607.48 | $3,832,288.89 | $5,264,896.37 |
| **2025** | 7,493 | 1,597 | 5,896 | 4,401 | $970,944.95 | $4,128,526.07 | $5,099,471.02 |

---

## 3. Volume, Customer & Operational KPIs

| KPI | Definition / Basis | Verified Value |
| --- | --- | ---: |
| **Total Unique Orders** | `DISTINCTCOUNT(order_id)` across all statuses | `45,000` |
| **Completed (Delivered) Orders** | `order_status = 'Delivered'` (`94,293` order lines) | `42,401` |
| **Cancelled Orders** | `order_status = 'Cancelled'` (`4,886` lines) | `2,210` (`4.91%` rate) |
| **Pending Orders** | `order_status = 'Pending'` (`821` lines) | `389` |
| **Registered / Active Customers** | Total customers vs. customers with 1+ delivered order | `10,000` / `9,017` |
| **Repeat Customers (2+ Orders)** | Active customers with 2+ delivered orders (3-year window) | `7,915` (`87.78%` rate) |
| **Avg Orders per Active Customer** | `Completed Orders / Active Customers` | `4.70` |
| **Avg Fulfillment Time** | Order-level average days from order date to ship date | `1.50` days |
| **Avg Delivery Time** | Order-level average days from order date to delivery date | `6.54` days |
| **On-Time Delivery Rate** | `16,359 / 42,356` delivered orders with promised & actual dates | `38.62%` (`61.38%` late) |
| **Return Records / Units** | Total return rows / returned units (`7,705` returned orders) | `8,350` / `10,519` units |

---

## 4. Marketing & Target KPIs

| KPI | Definition / Basis | Verified Value |
| --- | --- | ---: |
| **Total Marketing Spend** | `SUM(fact_marketing[spend_usd])` (`month × market × channel`) | `$1,183,481.58` |
| **Impressions / Clicks / Sessions** | Aggregated channel delivery metrics | `64,314,015` / `2,913,016` / `2,511,308` |
| **CTR / CPC / CPM** | `Clicks/Impressions`, `Spend/Clicks`, `Spend/Impressions × 1,000` | `4.53%` / `$0.41` / `$18.40` |
| **Revenue Target / Achievement** | Delivered revenue vs. `fact_targets[revenue_target_usd]` | `$15,827,663.19` / `94.04%` (`-$943,017.63`) |
| **Gross Profit Target / Achievement** | Gross profit vs. `fact_targets[profit_target_usd]` | `$4,026,017.15` / `156.60%` (`+$2,278,826.89`) |

*Note: Channel-associated marketing ratios (e.g., Paid Search `8.08×` revenue-to-spend) are directional estimates aligned on `(month, market, channel)`, not causal attribution.*
