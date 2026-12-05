

USE RetailDW;
GO


DELETE FROM analytics.fact_orders;
DBCC CHECKIDENT ('analytics.fact_orders', RESEED, 0);

TRUNCATE TABLE analytics.dim_customer;
TRUNCATE TABLE analytics.dim_product;
TRUNCATE TABLE analytics.dim_region;
DELETE FROM analytics.dim_date;
PRINT 'All analytics tables cleared.';
GO

-- ============================================================
-- STEP 1 — POPULATE dim_date
-- ============================================================
;WITH all_dates AS (
    SELECT DISTINCT TRY_CONVERT(DATE, [Order Date], 101) AS d FROM staging.raw_orders
    UNION
    SELECT DISTINCT TRY_CONVERT(DATE, [Ship Date],  101) AS d FROM staging.raw_orders
)
INSERT INTO analytics.dim_date (date_key, full_date, [year], [quarter], month_num, month_name, is_weekend)
SELECT
    CAST(FORMAT(d, 'yyyyMMdd') AS INT)  AS date_key,
    d                                    AS full_date,
    YEAR(d)                              AS [year],
    DATEPART(QUARTER, d)                 AS [quarter],
    MONTH(d)                             AS month_num,
    DATENAME(MONTH, d)                   AS month_name,
    CASE WHEN DATENAME(WEEKDAY, d) IN ('Saturday','Sunday') THEN 1 ELSE 0 END AS is_weekend
FROM all_dates
WHERE d IS NOT NULL;

PRINT CONCAT('dim_date rows: ', (SELECT COUNT(*) FROM analytics.dim_date), ' (expect ~1238)');
GO

-- ============================================================
-- STEP 2 — POPULATE dim_region
-- ============================================================
INSERT INTO analytics.dim_region (region_name, country)
SELECT DISTINCT
    LTRIM(RTRIM([Region])),
    ISNULL(LTRIM(RTRIM([Country])), 'United States')
FROM staging.raw_orders
WHERE [Region] IS NOT NULL;

PRINT CONCAT('dim_region rows: ', (SELECT COUNT(*) FROM analytics.dim_region), ' (expect 4)');
GO

-- ============================================================
-- STEP 3 — POPULATE dim_product
-- ============================================================
;WITH ranked AS (
    SELECT
        [Product ID]   AS product_id,
        [Product Name] AS product_name,
        [Category]     AS category,
        [Sub-Category] AS sub_category,
        ROW_NUMBER() OVER (PARTITION BY [Product ID] ORDER BY [Row ID]) AS rn
    FROM staging.raw_orders
    WHERE [Product ID] IS NOT NULL
)
INSERT INTO analytics.dim_product (product_id, product_name, category, sub_category)
SELECT product_id, product_name, category, sub_category
FROM ranked
WHERE rn = 1;

PRINT CONCAT('dim_product rows: ', (SELECT COUNT(*) FROM analytics.dim_product), ' (expect ~1862)');
GO

-- ============================================================
-- STEP 4 — POPULATE dim_customer
-- ============================================================
;WITH ranked AS (
    SELECT
        [Customer ID]   AS customer_id,
        [Customer Name] AS customer_name,
        [Segment]       AS segment,
        [City]          AS city,
        [State]         AS [state],
        [Postal Code]   AS postal_code,
        ROW_NUMBER() OVER (PARTITION BY [Customer ID] ORDER BY [Row ID]) AS rn
    FROM staging.raw_orders
    WHERE [Customer ID] IS NOT NULL
)
INSERT INTO analytics.dim_customer (customer_id, customer_name, segment, city, [state], postal_code)
SELECT customer_id, customer_name, segment, city, [state], postal_code
FROM ranked
WHERE rn = 1;

PRINT CONCAT('dim_customer rows: ', (SELECT COUNT(*) FROM analytics.dim_customer), ' (expect ~793)');
GO

-- ============================================================
-- STEP 5 — POPULATE fact_orders
-- ============================================================
INSERT INTO analytics.fact_orders (
    order_id, order_date_key, ship_date_key,
    customer_key, product_key, region_key,
    ship_mode, quantity, discount, sales, profit
)
SELECT
    s.[Order ID]                                                 AS order_id,
    CAST(FORMAT(TRY_CONVERT(DATE, s.[Order Date], 101), 'yyyyMMdd') AS INT) AS order_date_key,
    CAST(FORMAT(TRY_CONVERT(DATE, s.[Ship Date],  101), 'yyyyMMdd') AS INT) AS ship_date_key,
    c.customer_key,
    p.product_key,
    r.region_key,
    s.[Ship Mode]                                                AS ship_mode,
    ISNULL(TRY_CAST(s.[Quantity]  AS INT),           0)          AS quantity,
    ISNULL(TRY_CAST(s.[Discount]  AS DECIMAL(5,4)),  0)          AS discount,
    ISNULL(TRY_CAST(s.[Sales]     AS DECIMAL(12,2)), 0)          AS sales,
    ISNULL(TRY_CAST(s.[Profit]    AS DECIMAL(12,2)), 0)          AS profit
FROM staging.raw_orders s
INNER JOIN analytics.dim_customer c ON c.customer_id = s.[Customer ID]
INNER JOIN analytics.dim_product  p ON p.product_id  = s.[Product ID]
INNER JOIN analytics.dim_region   r ON r.region_name = LTRIM(RTRIM(s.[Region]))
WHERE TRY_CONVERT(DATE, s.[Order Date], 101) IS NOT NULL
  AND TRY_CONVERT(DATE, s.[Ship Date],  101) IS NOT NULL;

PRINT CONCAT('fact_orders rows: ', (SELECT COUNT(*) FROM analytics.fact_orders), ' (expect 9994)');
GO

-- ── FINAL VALIDATION ───────────────────────────────────────
SELECT 'dim_date'     AS table_name, COUNT(*) AS rows_loaded FROM analytics.dim_date
UNION ALL SELECT 'dim_region',   COUNT(*) FROM analytics.dim_region
UNION ALL SELECT 'dim_product',  COUNT(*) FROM analytics.dim_product
UNION ALL SELECT 'dim_customer', COUNT(*) FROM analytics.dim_customer
UNION ALL SELECT 'fact_orders',  COUNT(*) FROM analytics.fact_orders;

SELECT
    ROUND(SUM(sales), 2)  AS total_sales_usd,
    ROUND(SUM(profit), 2) AS total_profit_usd,
    COUNT(DISTINCT order_id) AS unique_orders
FROM analytics.fact_orders;
GO


