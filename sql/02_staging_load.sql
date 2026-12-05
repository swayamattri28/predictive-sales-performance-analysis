
USE RetailDW;
GO


IF OBJECT_ID('staging.raw_orders', 'U') IS NOT NULL
BEGIN
    DROP TABLE staging.raw_orders;
    PRINT 'Old staging.raw_orders dropped.';
END
GO

-- ── CREATE STAGING TABLE ───────────────────────────────────

CREATE TABLE staging.raw_orders (
    [Row ID]         NVARCHAR(500) NULL,
    [Order ID]       NVARCHAR(500) NULL,
    [Order Date]     NVARCHAR(500) NULL,
    [Ship Date]      NVARCHAR(500) NULL,
    [Ship Mode]      NVARCHAR(500) NULL,
    [Customer ID]    NVARCHAR(500) NULL,
    [Customer Name]  NVARCHAR(500) NULL,
    [Segment]        NVARCHAR(500) NULL,
    [Country]        NVARCHAR(500) NULL,
    [City]           NVARCHAR(500) NULL,
    [State]          NVARCHAR(500) NULL,
    [Postal Code]    NVARCHAR(500) NULL,
    [Region]         NVARCHAR(500) NULL,
    [Product ID]     NVARCHAR(500) NULL,
    [Category]       NVARCHAR(500) NULL,
    [Sub-Category]   NVARCHAR(500) NULL,
    [Product Name]   NVARCHAR(500) NULL,
    [Sales]          NVARCHAR(500) NULL,
    [Quantity]       NVARCHAR(500) NULL,
    [Discount]       NVARCHAR(500) NULL,
    [Profit]         NVARCHAR(500) NULL
);
PRINT 'staging.raw_orders table created.';
GO

-- ── BULK INSERT FROM CSV ───────────────────────────────────
BULK INSERT staging.raw_orders
FROM 'C:\SuperstoreProject\superstore.csv'
WITH (
    FIELDTERMINATOR = ',',
    ROWTERMINATOR   = '0x0a',   
    FIRSTROW        = 2,       
    CODEPAGE        = '65001',  
    TABLOCK,
    KEEPNULLS,
    MAXERRORS       = 10
);
PRINT 'BULK INSERT complete.';
GO

-- ── VALIDATION ─────────────────────────────────────────────
SELECT COUNT(*) AS row_count_should_be_9994
FROM staging.raw_orders;
-- EXPECTED: 9994

SELECT TOP 5 *
FROM staging.raw_orders;

GO


