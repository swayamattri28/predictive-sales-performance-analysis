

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
Go
