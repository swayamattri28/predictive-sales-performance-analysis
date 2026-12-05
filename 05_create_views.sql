-- ============================================================
-- FILE 06 of 13: 05_create_views.sql
-- DEPENDS ON: File 05 (fact_orders + dims fully populated)
-- RUN ORDER: File 6 of 13
-- ESTIMATED TIME: 2 minutes
-- PURPOSE: Build 4 analytical views (3 for Power BI + 1 for ML pipeline)
-- RE-RUN SAFE: Yes (CREATE OR ALTER on every view)
-- ============================================================

-- [PRE-RUN CHECKLIST]
--   [ ] fact_orders has 9994 rows
--   [ ] dim_date, dim_customer, dim_product, dim_region populated
--   [ ] You are connected to RetailDW

-- [TRIPLE VERIFICATION]
-- VERIFICATION 1 (Logic): vw_monthly_sales aggregates by region+category
--   per month. vw_category_profit ranks sub-categories within category.
--   vw_rep_performance groups by segment+region+state. vw_ml_feature_set
--   is monthly granularity per category — perfect input for ML.
-- VERIFICATION 2 (Syntax): CREATE OR ALTER VIEW (re-run safe). RANK() OVER
--   correctly partitioned. DATEFROMPARTS produces valid month_start_date.
--   ROUND applied to all monetary aggregates.
-- VERIFICATION 3 (Dependencies): All views reference analytics.* tables
--   built in Files 04 and 05. No circular dependencies.

USE RetailDW;
GO

-- ============================================================
-- VIEW 1 — vw_monthly_sales
-- Powers the time-series page in Power BI
-- ============================================================
CREATE OR ALTER VIEW analytics.vw_monthly_sales AS
SELECT
    d.[year],
    d.month_num,
    d.month_name,
    DATEFROMPARTS(d.[year], d.month_num, 1)               AS month_start_date,
    r.region_name                                          AS region,
    p.category,
    ROUND(SUM(f.sales),  2)                                AS total_sales,
    ROUND(SUM(f.profit), 2)                                AS total_profit,
    SUM(f.quantity)                                        AS total_quantity,
    ROUND(AVG(f.discount), 4)                              AS avg_discount,
    ROUND(CASE WHEN SUM(f.sales) = 0 THEN 0
               ELSE 100.0 * SUM(f.profit) / SUM(f.sales) END, 2) AS profit_margin_pct
FROM analytics.fact_orders f
JOIN analytics.dim_date    d ON d.date_key   = f.order_date_key
JOIN analytics.dim_region  r ON r.region_key = f.region_key
JOIN analytics.dim_product p ON p.product_key = f.product_key
GROUP BY d.[year], d.month_num, d.month_name, r.region_name, p.category;
GO

-- Spot check
SELECT TOP 5 * FROM analytics.vw_monthly_sales ORDER BY [year], month_num;
GO

-- ============================================================
-- VIEW 2 — vw_category_profit
-- Ranks sub-categories within each category by profit
-- ============================================================
CREATE OR ALTER VIEW analytics.vw_category_profit AS
SELECT
    p.category,
    p.sub_category,
    d.[year],
    COUNT(DISTINCT f.order_id)                             AS order_count,
    ROUND(SUM(f.sales),  2)                                AS total_sales,
    ROUND(SUM(f.profit), 2)                                AS total_profit,
    ROUND(AVG(f.discount), 4)                              AS avg_discount,
    ROUND(CASE WHEN SUM(f.sales) = 0 THEN 0
               ELSE 100.0 * SUM(f.profit) / SUM(f.sales) END, 2) AS profit_margin_pct,
    RANK() OVER (
        PARTITION BY p.category, d.[year]
        ORDER BY SUM(f.profit) DESC
    ) AS profit_rank_in_category
FROM analytics.fact_orders f
JOIN analytics.dim_product p ON p.product_key = f.product_key
JOIN analytics.dim_date    d ON d.date_key    = f.order_date_key
GROUP BY p.category, p.sub_category, d.[year];
GO

SELECT TOP 5 * FROM analytics.vw_category_profit ORDER BY category, [year], profit_rank_in_category;
GO

-- ============================================================
-- VIEW 3 — vw_rep_performance
-- Customer-segment performance across geographies
-- ============================================================
CREATE OR ALTER VIEW analytics.vw_rep_performance AS
SELECT
    c.segment,
    r.region_name                                          AS region,
    c.[state],
    d.[year],
    COUNT(DISTINCT c.customer_key)                         AS unique_customers,
    COUNT(DISTINCT f.order_id)                             AS order_count,
    ROUND(SUM(f.sales),  2)                                AS total_sales,
    ROUND(SUM(f.profit), 2)                                AS total_profit,
    ROUND(SUM(f.sales) * 1.0 / NULLIF(COUNT(DISTINCT f.order_id),0), 2) AS avg_order_value,
    ROUND(SUM(f.profit) * 1.0 / NULLIF(COUNT(DISTINCT c.customer_key),0), 2) AS profit_per_customer
FROM analytics.fact_orders   f
JOIN analytics.dim_customer  c ON c.customer_key = f.customer_key
JOIN analytics.dim_region    r ON r.region_key   = f.region_key
JOIN analytics.dim_date      d ON d.date_key     = f.order_date_key
GROUP BY c.segment, r.region_name, c.[state], d.[year];
GO

SELECT TOP 5 * FROM analytics.vw_rep_performance ORDER BY total_sales DESC;
GO

-- ============================================================
-- VIEW 4 — vw_ml_feature_set
-- Direct input to the Python notebook (one row per month×category×region×segment)
-- ============================================================
CREATE OR ALTER VIEW analytics.vw_ml_feature_set AS
SELECT
    d.[year],
    d.[quarter],
    d.month_num,
    p.category,
    r.region_name AS region,
    c.segment,
    ROUND(SUM(f.sales),  2)  AS monthly_sales,
    ROUND(SUM(f.profit), 2)  AS monthly_profit,
    SUM(f.quantity)          AS monthly_qty,
    ROUND(AVG(f.discount),4) AS avg_discount
FROM analytics.fact_orders   f
JOIN analytics.dim_date      d ON d.date_key    = f.order_date_key
JOIN analytics.dim_product   p ON p.product_key = f.product_key
JOIN analytics.dim_region    r ON r.region_key  = f.region_key
JOIN analytics.dim_customer  c ON c.customer_key= f.customer_key
GROUP BY d.[year], d.[quarter], d.month_num, p.category, r.region_name, c.segment;
GO

SELECT TOP 5 * FROM analytics.vw_ml_feature_set ORDER BY [year], month_num;
GO

-- ── FINAL VERIFICATION ─────────────────────────────────────
SELECT TABLE_NAME
FROM INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA = 'analytics'
ORDER BY TABLE_NAME;
-- EXPECTED: 4 rows (vw_category_profit, vw_ml_feature_set, vw_monthly_sales, vw_rep_performance)
GO

PRINT '========================================';
PRINT 'FILE 06 COMPLETE.';
PRINT 'Next: run 06_verify_database.sql (File 07).';
PRINT '========================================';
GO

-- [TROUBLESHOOT]
-- ERROR 1: "Invalid object name 'analytics.fact_orders'"
--   → File 04 (03_create_tables.sql) did not run. Run it first.
--
-- ERROR 2: View creates successfully but returns 0 rows
--   → File 05 (04_etl_load.sql) did not populate the tables. Run it,
--     then re-run this file (CREATE OR ALTER will refresh).
--
-- ERROR 3: "Column 'month_num' is ambiguous"
--   → JOIN alias missing. Every column reference uses table aliases
--     (d., p., r., c., f.) — verify you copied the views unmodified.
--
-- ERROR 4: "Cannot use UPDATE with view because the view is not
--          updatable" — you tried to INSERT into a view
--   → Views here are READ-ONLY by design. Insert into base tables only.
