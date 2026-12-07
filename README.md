# UPI & Digital Payments in India (PhonePe Pulse Analysis)

An end-to-end data analytics portfolio project exploring how digital payments have grown, shifted across payment categories, and diverged across Indian states and districts from **Q1 2018 to Q3 2026** using the open **PhonePe Pulse** dataset.

> **Important Scope Note:** This project analyzes **PhonePe platform data only**—not total industry-wide UPI volume across all payment apps.

---

## 1. Problem Statement
Digital payments in India scaled dramatically between 2018 and 2026, but growth is not uniform across regions, ticket sizes, or payment use cases. Using 35 quarters of open PhonePe Pulse data, this project answers six questions:
1. How fast did national transaction count and rupee value grow quarter by quarter and year over year?
2. How has the average transaction value (`amount / count`) changed as digital payments went mainstream?
3. Which payment categories (`P2P`, `Retail`, `Utility`) grew fastest, and how did the category mix shift since 2018?
4. Which states lead or lag in usage depth (transactions per registered user) and average ticket size?
5. Which districts grew fastest over the last two years (`2024 Q3 → 2026 Q3`), after filtering out tiny bases?
6. How do **Kerala's 14 districts** compare with the national average on growth and transactions per user?

Additionally, a transparent time-series forecast projects national PhonePe transaction counts for the next 4 quarters (`2026 Q4 – 2027 Q3`).

---

## 2. Data Source & Licence
- **Source:** [PhonePe Pulse Open Data](https://github.com/PhonePe/pulse)
- **Licence:** [Community Data License Agreement – Permissive – Version 2.0 (CDLA-Permissive-2.0)](https://github.com/PhonePe/pulse/blob/main/LICENSE)
- **Coverage:** **Q1 2018 (Jan–Mar)** through **Q3 2026 (Jul–Sep)** across India (national), **36 states/UTs**, and **780+ districts**.
- **Attribution:** Data provided by PhonePe under CDLA-Permissive-2.0. Raw data is excluded from this repository via `.gitignore`; see [How to Run](#7-how-to-run) to re-download it.

---

## 3. Method & Project Structure

```text
upi-digital-payments-india/
├── src/
│   ├── flatten.py               # Flattens raw JSONs -> standardized Parquet tables + geo mapping
│   └── queries.sql              # 6 DuckDB SQL queries answering the core analytical questions
├── notebooks/
│   ├── 01_sql_analysis.ipynb    # Executes queries.sql in DuckDB and exports CSVs for Power BI
│   ├── 02_visualizations.ipynb  # Builds and saves clean Matplotlib/Seaborn charts
│   └── 03_forecasting.ipynb     # Seasonal Naive, Holt-Winters, and SARIMA backtest + forecast
├── reports/
│   └── figures/                 # Saved PNG charts (01–07)
├── data/                        # Gitignored (data/raw/ and data/processed/)
├── .env.example
├── .gitignore
└── requirements.txt
```

**Pipeline workflow:**
1. **Ingest & Flatten (`src/flatten.py`):** Parses thousands of nested JSON files from `data/raw/data/`, standardizes state/district names (removes `"district"`, fixes `&` and hyphens, applies title case), creates a `geo_name_mapping.parquet` table for map joins, and saves tidy Parquet tables in `data/processed/`.
2. **SQL Analysis (`src/queries.sql`, `notebooks/01_sql_analysis.ipynb`):** Queries the Parquet files directly with **DuckDB** and exports clean CSV tables to `data/processed/` for Power BI.
3. **Visual Storytelling (`notebooks/02_visualizations.ipynb`):** Produces labeled charts in `reports/figures/`.
4. **Time-Series Forecasting (`notebooks/03_forecasting.ipynb`):** Compares a Seasonal Naive baseline against Holt-Winters and SARIMA on a 4-quarter holdout (`2025-Q4` to `2026-Q3`) before forecasting `2026-Q4` to `2027-Q3`.

---

## 4. Key Findings

### 1. Sustained National Scale with Maturing YoY Growth
PhonePe quarterly volume grew from **140.0 million** transactions (**₹172.5 billion**) in `2018-Q1` to **40.37 billion** transactions (**₹45.13 trillion**) in `2026-Q3`. Year-over-year growth matured to **+22.31%** in transaction count and **+18.30%** in value by `2026-Q3`.

![PhonePe National Quarterly Growth](reports/figures/01_national_growth.png)

### 2. Smaller Everyday Tickets Replaced Larger Transfers
Average transaction value rose from **₹1,233** (`2018-Q1`) to a peak of **₹1,907** (`2020-Q3`), then declined steadily to **₹1,118** (`2026-Q3`) as small-ticket daily merchant and retail payments proliferated.

![Average Transaction Value Over Time](reports/figures/02_avg_transaction_value.png)

### 3. Retail Dominates Volume While Utility Grew Fastest
Comparing `2018 Q1–Q3` vs. `2026 Q1–Q3` (an apples-to-apples 9-month comparison):
- **Utility** grew fastest in relative terms (**277.6×**), expanding its share from **3.31%** to **5.42%**.
- **Retail** grew **219.3×** and climbed from **49.10%** to **63.56%** (+14.46 percentage points), becoming the primary driver of PhonePe volume.
- **P2P** grew **110.4×**, shifting from **47.59%** down to **31.02%** of total transactions.

![Payment Category Mix and Growth](reports/figures/03_category_mix.png)

### 4. Sharp Regional Gaps in Usage Depth and Ticket Size (`2026 Q3`)
- **Transactions per registered user:** Highest in **Telangana (109.1)**, **Andhra Pradesh (98.0)**, and **Karnataka (88.8)**; lowest in **Mizoram (13.9)**, **Manipur (14.0)**, **Tripura (19.7)**, and **Kerala (20.2)**.
- **Average transaction value:** Highest in **Ladakh (₹1,561)**, **Manipur (₹1,510)**, and **Andhra Pradesh (₹1,362)**; lowest in **Dadra and Nagar Haveli and Daman and Diu (₹794)** and **Assam (₹886)**.

![Top and Bottom States](reports/figures/04_state_rankings.png)

### 5. Rapid District-Level Expansion in Delhi & Assam (`2024 Q3 → 2026 Q3`)
Filtering to **581 districts** with at least **5 million** transactions in `2024-Q3` to avoid tiny-base outliers, **North East Delhi (+133.95%)** led 2-year growth, followed closely by several Assam districts (**Darrang +118.72%**, **Morigaon +113.95%**, **Hojai +111.65%**, **Sribhumi +110.88%**, **Kamrup +106.73%**) and **Jamnagar, Gujarat (+112.33%)**.

![Top 15 Fastest-Growing Districts](reports/figures/05_fastest_growing_districts.png)

### 6. Kerala Districts: Lower PhonePe Frequency, Above-Average Growth
All 14 districts in Kerala sit below the national average of **55.35 transactions per registered user** (`2026-Q3`), ranging from **16.66** (Pathanamthitta) to **24.46** (Ernakulam)—likely reflecting higher competition from other UPI apps or different payment habits on PhonePe. However, **9 of 14 Kerala districts** beat the national 2-year growth rate (**56.31%**), led by **Kasargod (+76.10%)** and **Idukki (+72.23%)**.

![Kerala Districts vs National Average](reports/figures/06_kerala_vs_national.png)

---

## 5. Forecast Results (PhonePe Data Only)
We evaluated three explainable methods on the last 4 known quarters (`2025-Q4` to `2026-Q3`) after training on `2018-Q1` to `2025-Q3`:

| Model | MAE (Billions) | RMSE (Billions) | MAPE (%) |
|---|---:|---:|---:|
| Seasonal Naive (Baseline) | 7.077 | 7.086 | 18.86% |
| Holt-Winters (Additive Trend & Seasonality) | 0.511 | 0.606 | 1.33% |
| SARIMA `(1,1,0)(0,1,0,4)` | 0.364 | 0.398 | 1.00% |

Refitting on all 35 quarters projects PhonePe national volume rising from **40.37B** in `2026-Q3` to **47.64B–48.01B** by `2027-Q3` *(PhonePe transactions only)*:

| Quarter | Holt-Winters (B) | SARIMA (B) | SARIMA 95% CI (B) |
|---|---:|---:|---|
| `2026-Q4` | 42.31 | 42.20 | 41.13 – 43.27 |
| `2027-Q1` | 44.11 | 43.53 | 41.74 – 45.33 |
| `2027-Q2` | 46.06 | 45.94 | 43.55 – 48.33 |
| `2027-Q3` | 48.01 | 47.64 | 44.75 – 50.54 |

![National Transaction Count Backtest and Forecast](reports/figures/07_forecast_national_count.png)

---

## 6. Limitations
1. **PhonePe Only — Not All of UPI:** Metrics reflect PhonePe's platform activity only, not total UPI transactions across Google Pay, Paytm, BHIM, or bank apps. Regional differences may partly reflect PhonePe's local market share.
2. **Aggregate Data Only:** There are no individual transactions, user demographics, or merchant-level records.
3. **Refreshed Schema Constraints:** In PhonePe Pulse's restated dataset (`2018 Q1–2026 Q3`), category-level JSONs (`aggregated/transaction`) publish transaction `count` only (no rupee `amount` by category), and `user` JSONs publish cumulative `registeredCount` only (`appOpens` and device breakdowns are not included).
4. **Cumulative Registered Users:** `registeredCount` reflects life-till-date registrations up to a quarter, not quarterly active users.
5. **Short Forecast History:** With 35 quarterly points, forecasts extrapolate recent linear trend and seasonality and do not account for regulatory changes or sudden competitive shifts.

---

## 7. How to Run

### 1. Clone this repository & re-download raw PhonePe Pulse data
Raw data is excluded via `.gitignore`. Clone PhonePe Pulse into `data/raw/`:
```bash
git clone --depth 1 https://github.com/PhonePe/pulse.git data/raw
```

### 2. Create a virtual environment & install dependencies
```bash
python -m venv .venv
# Windows (PowerShell):
.\.venv\Scripts\Activate.ps1
# macOS / Linux:
# source .venv/bin/activate

pip install -r requirements.txt
```

### 3. Flatten raw JSONs into Parquet
```bash
python src/flatten.py
```

### 4. Run the notebooks in order
Open and run:
1. `notebooks/01_sql_analysis.ipynb` (executes `src/queries.sql` in DuckDB and exports CSVs to `data/processed/`)
2. `notebooks/02_visualizations.ipynb` (saves charts to `reports/figures/`)
3. `notebooks/03_forecasting.ipynb` (runs backtest and 4-quarter forecast)

---

## 8. Future Improvements
- **Merchant Acceptance Analysis:** Incorporate the newly added `aggregated/merchant` and `map/merchant` cuts to compare merchant onboarding density against retail payment growth.
- **Power BI Dashboard:** Connect the exported CSVs in `data/processed/` and `geo_name_mapping.parquet` to an interactive Power BI report with India state/district choropleth maps.
- **Industry Benchmarking:** Pair PhonePe Pulse data with NPCI's monthly UPI totals to estimate PhonePe's share trends over time.
- **Per-Capita Normalization:** Join district data with Census/population projections to measure penetration per adult resident rather than per registered PhonePe user.
