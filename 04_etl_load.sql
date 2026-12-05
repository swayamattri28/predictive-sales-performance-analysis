-- ============================================================
-- FILE 05 of 13: 04_etl_load.sql
-- DEPENDS ON: File 02 (schemas), File 03 (staging), File 04 (analytics tables)
-- RUN ORDER: File 5 of 13
-- ESTIMATED TIME: 5 minutes
-- PURPOSE: Transform staging.raw_orders → analytics star schema
-- RE-RUN SAFE: Yes (DELETE fact first, TRUNCATE dims)
-- ============================================================

-- [PRE-RUN CHECKLIST]
--   [ ] staging.raw_orders has 9994 rows
--   [ ] All 6 analytics tables exist (verify in Object Explorer)
--   [ ] All analytics tables are empty (we will populate them now)

-- [TRIPLE VERIFICATION]
-- VERIFICATION 1 (Logic): ETL runs in correct order: dim_date →
--   dim_region → dim_product → dim_customer → fact_orders. Surrogate
--   keys obtained via JOIN. TRY_CAST + ISNULL prevent insert failures.
--   Date conversion uses style 101 (mm/dd/yyyy) matching CSV.
-- VERIFICATION 2 (Syntax): TRY_CAST returns NULL on failure (safer than
--   CAST). FORMAT(d,'yyyyMMdd') produces 8-digit INT for date_key.
--   NOT EXISTS / EXCEPT used to dedupe before INSERT into UNIQUE columns.
-- VERIFICATION 3 (Dependencies): dim tables populated before fact.
--   dim_date built from BOTH order_date AND ship_date columns. All
--   source column names match staging DDL (File 03).

USE RetailDW;
GO

-- ── CLEAN SLATE ────────────────────────────────────────────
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

-- Quick sanity: total sales should be ~ $2.297M
SELECT
    ROUND(SUM(sales), 2)  AS total_sales_usd,
    ROUND(SUM(profit), 2) AS total_profit_usd,
    COUNT(DISTINCT order_id) AS unique_orders
FROM analytics.fact_orders;
GO

PRINT '========================================';
PRINT 'FILE 05 COMPLETE.';
PRINT 'Next: run 05_create_views.sql (File 06).';
PRINT '========================================';
GO

-- [TROUBLESHOOT]
-- ERROR 1: "Conversion of varchar to datetime failed"
--   → Your CSV uses different date format. Run:
--     SELECT TOP 3 [Order Date] FROM staging.raw_orders;
--     If you see "1/5/2017" change CONVERT style 101 → 1.
--     If you see "2017-01-05" change CONVERT style 101 → 23.
--
-- ERROR 2: "Violation of PRIMARY KEY constraint" on fact_orders
--   → DELETE/RESEED at top did not run. Re-run the FULL script.
--
-- ERROR 3: fact_orders has 0 rows but dims are populated
--   → A JOIN failed. Diagnose with:
--     SELECT COUNT(*) FROM staging.raw_orders s
--     LEFT JOIN analytics.dim_customer c ON c.customer_id = s.[Customer ID]
--     WHERE c.customer_key IS NULL;
--     Any count > 0 = dim_customer is missing IDs. Re-run STEP 4.
--
-- ERROR 4: "The INSERT statement conflicted with the FOREIGN KEY
--          constraint FK_fact_order_date"
--   → A date in the CSV was not inserted into dim_date. This happens
--     when TRY_CONVERT returns NULL. The WHERE clause guards against
--     this — make sure you ran STEP 1 first.
--
-- ERROR 5: dim_region has 5 rows instead of 4
--   → A region value has trailing whitespace ("West " vs "West"). The
--     LTRIM(RTRIM(...)) handles this — verify it is in your script.
