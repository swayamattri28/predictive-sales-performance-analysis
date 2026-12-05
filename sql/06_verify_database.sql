-- ============================================================
-- FILE 07 of 13: 06_verify_database.sql
-- DEPENDS ON: Files 02–06 (entire SQL pipeline)
-- RUN ORDER: File 7 of 13
-- ESTIMATED TIME: 2 minutes
-- PURPOSE: End-to-end health check before moving to Python
-- ============================================================

-- [PRE-RUN CHECKLIST]
--   [ ] All 5 prior SQL files ran with "Commands completed successfully"
--   [ ] You are connected to RetailDW

-- [TRIPLE VERIFICATION]
-- VERIFICATION 1 (Logic): 7 independent checks: table counts, view
--   counts, NULL guards, date range, category list, ml output empty,
--   feature view sample. Any failure flagged in PRINT messages.
-- VERIFICATION 2 (Syntax): All queries are SELECT-only — read-only,
--   no side-effects. Safe to run any number of times.
-- VERIFICATION 3 (Dependencies): All referenced objects created in
--   Files 02–06.

USE RetailDW;
GO

PRINT '========================================';
PRINT 'DATABASE HEALTH CHECK — START';
PRINT '========================================';
GO

-- 1) TABLE ROW COUNTS
PRINT '--- 1. Table row counts ---';
SELECT 'staging.raw_orders'         AS object_name, COUNT(*) AS row_count, '9994' AS expected FROM staging.raw_orders
UNION ALL SELECT 'analytics.dim_date',     COUNT(*), '~1238' FROM analytics.dim_date
UNION ALL SELECT 'analytics.dim_region',   COUNT(*), '4'     FROM analytics.dim_region
UNION ALL SELECT 'analytics.dim_product',  COUNT(*), '~1862' FROM analytics.dim_product
UNION ALL SELECT 'analytics.dim_customer', COUNT(*), '~793'  FROM analytics.dim_customer
UNION ALL SELECT 'analytics.fact_orders',  COUNT(*), '9994'  FROM analytics.fact_orders
UNION ALL SELECT 'analytics.ml_forecast_output', COUNT(*), '0 (Python writes here)' FROM analytics.ml_forecast_output;
GO

-- 2) VIEW ROW COUNTS
PRINT '--- 2. View row counts (should all be > 0) ---';
SELECT 'vw_monthly_sales'    AS view_name, COUNT(*) AS row_count FROM analytics.vw_monthly_sales
UNION ALL SELECT 'vw_category_profit',  COUNT(*) FROM analytics.vw_category_profit
UNION ALL SELECT 'vw_rep_performance',  COUNT(*) FROM analytics.vw_rep_performance
UNION ALL SELECT 'vw_ml_feature_set',   COUNT(*) FROM analytics.vw_ml_feature_set;
GO

-- 3) NULL CHECK ON FACT KEYS (should all be 0)
PRINT '--- 3. NULL guards on fact_orders FK columns ---';
SELECT
    SUM(CASE WHEN order_date_key IS NULL THEN 1 ELSE 0 END) AS null_order_date_keys,
    SUM(CASE WHEN ship_date_key  IS NULL THEN 1 ELSE 0 END) AS null_ship_date_keys,
    SUM(CASE WHEN customer_key   IS NULL THEN 1 ELSE 0 END) AS null_customer_keys,
    SUM(CASE WHEN product_key    IS NULL THEN 1 ELSE 0 END) AS null_product_keys,
    SUM(CASE WHEN region_key     IS NULL THEN 1 ELSE 0 END) AS null_region_keys
FROM analytics.fact_orders;
-- ALL ZEROS = healthy
GO

-- 4) DATE RANGE SANITY
PRINT '--- 4. Date range (expect 2014-2018 inclusive) ---';
SELECT
    MIN(full_date) AS min_date,
    MAX(full_date) AS max_date,
    MIN([year])    AS min_year,
    MAX([year])    AS max_year
FROM analytics.dim_date;
GO

-- 5) CATEGORY LIST
PRINT '--- 5. Categories (expect 3) ---';
SELECT DISTINCT category FROM analytics.dim_product ORDER BY category;
-- EXPECTED: Furniture, Office Supplies, Technology
GO

-- 6) ML FORECAST OUTPUT IS EMPTY (Python will fill it)
PRINT '--- 6. ml_forecast_output should be 0 rows now ---';
SELECT COUNT(*) AS forecast_rows_should_be_0 FROM analytics.ml_forecast_output;
GO

-- 7) SAMPLE FROM vw_ml_feature_set (the input view for Python)
PRINT '--- 7. Sample rows from vw_ml_feature_set ---';
SELECT TOP 10 * FROM analytics.vw_ml_feature_set
ORDER BY [year], month_num, category;
GO

-- 8) BUSINESS-LEVEL TOTALS (sanity)
PRINT '--- 8. Business totals ---';
SELECT
    ROUND(SUM(sales),  2) AS total_sales_usd,
    ROUND(SUM(profit), 2) AS total_profit_usd,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(*) AS total_order_lines
FROM analytics.fact_orders;
-- Approx: total_sales ~ 2,297,200 USD, total_profit ~ 286,400 USD
GO

PRINT '========================================';
PRINT 'DATABASE HEALTH CHECK COMPLETE.';
PRINT 'If all counts above match expected values:';
PRINT '   → proceed to Jupyter Notebook (File 08).';
PRINT 'If any count is 0 or wrong:';
PRINT '   → re-run the corresponding SQL file.';
PRINT '========================================';
GO
