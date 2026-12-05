-- ============================================================
-- FILE 03 of 13: 02_staging_load.sql
-- DEPENDS ON: File 02 (RetailDW + staging schema exist)
-- RUN ORDER: File 3 of 13
-- ESTIMATED TIME: 3 minutes
-- PURPOSE: Bulk-load raw superstore.csv into staging.raw_orders
-- RE-RUN SAFE: Yes (DROP TABLE IF EXISTS at top)
-- ============================================================

-- [PRE-RUN CHECKLIST]
--   [ ] 01_create_database.sql ran with "Commands completed successfully"
--   [ ] RetailDW appears in SSMS Object Explorer under Databases
--   [ ] superstore.csv is at FROM 'C:\PATH\TO\YOUR\superstore.csv'
--   [ ] (Verify: File Explorer → C:\SuperstoreProject → see the .csv file)
--   [ ] CSV has not been opened-and-saved by Excel (date format would be corrupted)

-- [TRIPLE VERIFICATION]
-- VERIFICATION 1 (Logic): All 21 CSV columns mapped as NVARCHAR(500)
--   for safe raw loading. BULK INSERT skips header row (FIRSTROW=2).
--   Final SELECT COUNT(*) confirms 9994 rows loaded.
-- VERIFICATION 2 (Syntax): DROP TABLE IF EXISTS prevents duplicate-table
--   errors on re-run. BULK INSERT options correct for SQL Server 2022.
--   All column names bracketed because some contain spaces/hyphens.
-- VERIFICATION 3 (Dependencies): Requires RetailDW + staging schema
--   from File 02. The file C:\SuperstoreProject\superstore.csv must
--   exist on the SQL Server host machine (same PC as SSMS for Express).

USE RetailDW;
GO

-- ── DROP IF EXISTS ─────────────────────────────────────────
IF OBJECT_ID('staging.raw_orders', 'U') IS NOT NULL
BEGIN
    DROP TABLE staging.raw_orders;
    PRINT 'Old staging.raw_orders dropped.';
END
GO

-- ── CREATE STAGING TABLE ───────────────────────────────────
-- All columns NVARCHAR(500) — raw is sacred, no casting yet.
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
    ROWTERMINATOR   = '0x0a',   -- \n  (Unix LF — works for both LF and CRLF)
    FIRSTROW        = 2,        -- skip header
    CODEPAGE        = '65001',  -- UTF-8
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
-- EXPECTED: 5 rows of order data, all columns visible
GO

PRINT '========================================';
PRINT 'FILE 03 COMPLETE.';
PRINT 'If row count is 9994, run 03_create_tables.sql (File 04).';
PRINT 'If BULK INSERT failed, switch to OPTION B (Import Wizard) below.';
PRINT '========================================';
GO

-- ============================================================
-- OPTION B — IF BULK INSERT FAILED, USE SSMS IMPORT WIZARD
-- ============================================================
-- [MANUAL STEP — SSMS Import Flat File Wizard]
--   1. In SSMS Object Explorer, right-click "RetailDW" database.
--   2. Click "Tasks" → "Import Flat File...".
--   3. Welcome screen → Next.
--   4. Click "Browse" → navigate to C:\SuperstoreProject\superstore.csv.
--   5. Table name: raw_orders
--   6. Schema: staging  (type it manually if dropdown empty)
--   7. Next → review preview, all 21 columns should show data → Next.
--   8. On the "Modify Columns" screen, change EVERY column:
--        Data Type: nvarchar(500), Allow Nulls: ticked.
--   9. Next → Finish.
--   10. SUCCESS: green checkmarks → click Close.
--   11. Run validation queries above to confirm 9994 rows.

-- [TROUBLESHOOT — BULK INSERT]
-- ERROR 1: "Cannot bulk load because the file ... could not be opened.
--          Operating system error code 5 (Access is denied)"
--   → SQL Server service account cannot read the file.
--     Fix: Right-click superstore.csv → Properties → Security tab →
--     Edit → Add → type "Everyone" → OK → tick "Read & execute" →
--     OK. Re-run BULK INSERT.
--
-- ERROR 2: "Bulk load: An unexpected end of file was encountered"
--   → Open superstore.csv in Notepad (not Excel). File menu → Save As →
--     change Encoding to UTF-8 → Save (overwrite).
--
-- ERROR 3: "String or binary data would be truncated"
--   → Some cell has more than 500 chars. Change all NVARCHAR(500)
--     to NVARCHAR(1000) and re-run.
--
-- ERROR 4: Row count is 9993 or 9995
--   → 1-row mismatch usually = trailing blank line. Open CSV in
--     Notepad → press End to go to last line → ensure no extra blank
--     line below the last data row → Save → re-run.
--
-- ERROR 5: "Cannot bulk load. Invalid column number in the format file"
--   → CSV has commas inside quoted product names. Use OPTION B
--     (Import Wizard handles quoted strings correctly).
