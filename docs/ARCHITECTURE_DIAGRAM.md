# FILE 11 — ARCHITECTURE_DIAGRAM.md

## End-to-End Data Flow

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                       LAYER 1 — INGESTION (raw data)                         │
└──────────────────────────────────────────────────────────────────────────────┘

    superstore.csv (Kaggle, 9994 rows)
            │
            │  [BULK INSERT  /  FIELDTERMINATOR=','  /  CODEPAGE=UTF-8]
            │  tool: T-SQL    file: 02_staging_load.sql
            ▼
    staging.raw_orders   (21 NVARCHAR(500) columns — raw, untouched)

┌──────────────────────────────────────────────────────────────────────────────┐
│                LAYER 2 — DATA WAREHOUSE (cleaned star schema)                │
└──────────────────────────────────────────────────────────────────────────────┘

                          [TRY_CAST + CONVERT + JOIN]
                          tool: T-SQL    file: 04_etl_load.sql
                                       │
            ┌──────────────────────────┼──────────────────────────┐
            ▼                          ▼                          ▼
    analytics.dim_date          analytics.dim_region        analytics.dim_product
    (date_key INT PK,           (region_key IDENTITY PK,    (product_key IDENTITY PK,
     full_date, year,            region_name UNIQUE,         product_id UNIQUE,
     quarter, month_num,          country)                    name, category, sub_category)
     month_name, is_weekend)
                            analytics.dim_customer
                            (customer_key IDENTITY PK,
                             customer_id UNIQUE, name,
                             segment, city, state, postal)
                                       │
                                       ▼
                        analytics.fact_orders   (9,994 rows)
                        ┌───────────────────────────────────────┐
                        │ order_line_key  IDENTITY PK           │
                        │ order_id        NVARCHAR              │
                        │ order_date_key  FK → dim_date         │
                        │ ship_date_key   FK → dim_date         │
                        │ customer_key    FK → dim_customer     │
                        │ product_key     FK → dim_product      │
                        │ region_key      FK → dim_region       │
                        │ quantity, discount, sales, profit     │
                        │ profit_margin       (PERSISTED)       │
                        │ sales_after_discount (PERSISTED)      │
                        └───────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────────────────┐
│                       LAYER 3 — ANALYTICAL VIEWS                             │
└──────────────────────────────────────────────────────────────────────────────┘

                    [CREATE OR ALTER VIEW]
                    tool: T-SQL    file: 05_create_views.sql
                                       │
        ┌──────────────────────────────┼──────────────────────────────┐
        ▼                              ▼                              ▼
  vw_monthly_sales            vw_category_profit             vw_rep_performance
  (Power BI page 1)           (Power BI page 2)              (Power BI page 3)
                                       │
                                       ▼
                              vw_ml_feature_set
                              (input to ML pipeline)

┌──────────────────────────────────────────────────────────────────────────────┐
│                     LAYER 4 — MACHINE LEARNING (Python)                      │
└──────────────────────────────────────────────────────────────────────────────┘

                         [pyodbc + sqlalchemy.read_sql]
                         file: superstore_ml_pipeline.ipynb
                                       │
                                       ▼
                              pandas DataFrame
                                       │
                         [feature engineering]
                          • lag_1, lag_2, lag_3
                          • lag_profit_1/2/3
                          • rolling_mean_3m
                          • LabelEncoder(category)
                                       │
                         [chronological train/test split]
                          train: year <  max_year
                          test : year == max_year
                                       │
        ┌──────────────────────────────┴──────────────────────────────┐
        ▼                                                              ▼
  LinearRegression                                          RandomForestRegressor
  (baseline)                                                (n_estimators=300,
                                                             max_depth=12,
                                                             min_samples_leaf=2,
                                                             random_state=42)
        │                                                              │
        └────────────► metrics: RMSE / MAE / R² ◄──────────────────────┘
                                       │
                       [3-month rolling forecast per category]
                                       │
                                       ▼
                              forecast_df (pandas)
                                       │
                       [df.to_sql('ml_forecast_output')]
                                       ▼
                       analytics.ml_forecast_output  (SQL Server)

┌──────────────────────────────────────────────────────────────────────────────┐
│                     LAYER 5 — VISUALISATION (Power BI)                       │
└──────────────────────────────────────────────────────────────────────────────┘

                    [Get Data → SQL Server → Import mode]
                    file: Superstore_Dashboard.pbix
                                       │
                       loads: 5 tables + 2 views + ml_forecast_output
                                       │
                                       ▼
        ┌─────────────┬─────────────┬─────────────┬───────────────────┐
        ▼             ▼             ▼             ▼
  Page 1: Exec     Page 2: Cat.   Page 3: Region   Page 4: ML Forecast
  Overview         Deep-Dive      & Segment        (Random Forest output)
  (KPIs, time      (Treemap,      (Stacked col,    (Future months,
   series, map)    matrix)         donut, table)    forecast vs actual)
                                       │
                                       ▼
                       File → Export → PDF + screenshots
```

---

## Tooling Summary

| Layer | Tool | File that drives it |
|---|---|---|
| 1. Ingestion | SQL Server BULK INSERT | `02_staging_load.sql` |
| 2. DW | T-SQL ETL (TRY_CAST, JOIN) | `01_create_database.sql`, `03_create_tables.sql`, `04_etl_load.sql` |
| 3. Views | T-SQL CREATE OR ALTER VIEW | `05_create_views.sql` |
| 3. Health | T-SQL SELECT-only checks | `06_verify_database.sql` |
| 4. ML | Python (pandas + sklearn) | `superstore_ml_pipeline.ipynb` |
| 4. Writeback | sqlalchemy `to_sql` | Section 8 of notebook |
| 5. Viz | Power BI Desktop (Import + DAX) | `Superstore_Dashboard.pbix` |

## Why this layered design?
- **Separation of concerns.** Raw data is preserved in `staging` (audit trail). Cleaned model in `analytics`. Failures isolate to one layer.
- **Re-runnable.** Every script is idempotent — re-run any layer without breaking the others.
- **Multiple consumers, single source of truth.** Both Python and Power BI read from the same star schema → no version drift.
- **Production-realistic.** This is exactly how data warehouses are built in industry (Bronze → Silver → Gold pattern).
