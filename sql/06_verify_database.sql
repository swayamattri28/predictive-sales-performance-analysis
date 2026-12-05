

USE RetailDW;
GO

PRINT '========================================';
PRINT 'DATABASE HEALTH CHECK — START';
PRINT '========================================';
GO


PRINT '--- 1. Table row counts ---';
SELECT 'staging.raw_orders'         AS object_name, COUNT(*) AS row_count, '9994' AS expected FROM staging.raw_orders
UNION ALL SELECT 'analytics.dim_date',     COUNT(*), '~1238' FROM analytics.dim_date
UNION ALL SELECT 'analytics.dim_region',   COUNT(*), '4'     FROM analytics.dim_region
UNION ALL SELECT 'analytics.dim_product',  COUNT(*), '~1862' FROM analytics.dim_product
UNION ALL SELECT 'analytics.dim_customer', COUNT(*), '~793'  FROM analytics.dim_customer
UNION ALL SELECT 'analytics.fact_orders',  COUNT(*), '9994'  FROM analytics.fact_orders
UNION ALL SELECT 'analytics.ml_forecast_output', COUNT(*), '0 (Python writes here)' FROM analytics.ml_forecast_output;
GO

PRINT '--- 2. View row counts (should all be > 0) ---';
SELECT 'vw_monthly_sales'    AS view_name, COUNT(*) AS row_count FROM analytics.vw_monthly_sales
UNION ALL SELECT 'vw_category_profit',  COUNT(*) FROM analytics.vw_category_profit
UNION ALL SELECT 'vw_rep_performance',  COUNT(*) FROM analytics.vw_rep_performance
UNION ALL SELECT 'vw_ml_feature_set',   COUNT(*) FROM analytics.vw_ml_feature_set;
GO

PRINT '--- 3. NULL guards on fact_orders FK columns ---';
SELECT
    SUM(CASE WHEN order_date_key IS NULL THEN 1 ELSE 0 END) AS null_order_date_keys,
    SUM(CASE WHEN ship_date_key  IS NULL THEN 1 ELSE 0 END) AS null_ship_date_keys,
    SUM(CASE WHEN customer_key   IS NULL THEN 1 ELSE 0 END) AS null_customer_keys,
    SUM(CASE WHEN product_key    IS NULL THEN 1 ELSE 0 END) AS null_product_keys,
    SUM(CASE WHEN region_key     IS NULL THEN 1 ELSE 0 END) AS null_region_keys
FROM analytics.fact_orders;

GO

PRINT '--- 4. Date range (expect 2014-2018 inclusive) ---';
SELECT
    MIN(full_date) AS min_date,
    MAX(full_date) AS max_date,
    MIN([year])    AS min_year,
    MAX([year])    AS max_year
FROM analytics.dim_date;
GO


PRINT '--- 5. Categories (expect 3) ---';
SELECT DISTINCT category FROM analytics.dim_product ORDER BY category;

GO

PRINT '--- 6. ml_forecast_output should be 0 rows now ---';
SELECT COUNT(*) AS forecast_rows_should_be_0 FROM analytics.ml_forecast_output;
GO
    
PRINT '--- 7. Sample rows from vw_ml_feature_set ---';
SELECT TOP 10 * FROM analytics.vw_ml_feature_set
ORDER BY [year], month_num, category;
GO


PRINT '--- 8. Business totals ---';
SELECT
    ROUND(SUM(sales),  2) AS total_sales_usd,
    ROUND(SUM(profit), 2) AS total_profit_usd,
    COUNT(DISTINCT order_id) AS unique_orders,
    COUNT(*) AS total_order_lines
FROM analytics.fact_orders;

GO

