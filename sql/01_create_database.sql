-- ============================================================
-- FILE 02 of 13: 01_create_database.sql
-- DEPENDS ON: File 01 (software installed, SSMS connected)
-- RUN ORDER: File 2 of 13
-- ESTIMATED TIME: 2 minutes
-- PURPOSE: Create RetailDW database + staging and analytics schemas
-- RE-RUN SAFE: Yes (IF EXISTS guards on every object)
-- ============================================================

-- [PRE-RUN CHECKLIST]
--   [ ] SSMS is open and connected to SQL Server
--   [ ] Object Explorer panel is visible on the left
--   [ ] You are logged in as Windows Authentication
--   [ ] You can see folders: Databases, Security, Server Objects, etc.

-- [MANUAL STEP — How to run this SQL file in SSMS]
--   1. In SSMS, click "New Query" (top toolbar — blank-page icon).
--   2. A white text area opens. Click inside it.
--   3. Open this .sql file in Notepad → Ctrl+A → Ctrl+C.
--   4. Back in SSMS, Ctrl+A (clear), then Ctrl+V (paste).
--   5. Press F5 (or click green "Execute" button in toolbar).
--   6. Bottom panel must show: "Commands completed successfully".
--   7. SUCCESS: In Object Explorer, right-click "Databases" → Refresh.
--      You should now see "RetailDW" listed.

-- [TRIPLE VERIFICATION]
-- VERIFICATION 1 (Logic): Creates DB + 2 schemas. IF EXISTS guards
--   prevent errors on re-run. Logic correct.
-- VERIFICATION 2 (Syntax): USE master before CREATE DATABASE.
--   GO separators correct. CREATE SCHEMA wrapped in EXEC because
--   CREATE SCHEMA must be the only statement in its batch. Correct.
-- VERIFICATION 3 (Dependencies): Only depends on SQL Server existing.
--   No prior scripts required. Correct.

USE master;
GO

-- ── CREATE DATABASE ─────────────────────────────────────────
IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'RetailDW')
BEGIN
    CREATE DATABASE RetailDW;
    PRINT 'RetailDW database created successfully.';
END
ELSE
BEGIN
    PRINT 'RetailDW already exists. Skipping creation.';
END
GO

USE RetailDW;
GO

-- ── CREATE STAGING SCHEMA ──────────────────────────────────
-- Holds raw CSV data exactly as-is. Untransformed. Audit-friendly.
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'staging')
BEGIN
    EXEC('CREATE SCHEMA staging');
    PRINT 'staging schema created.';
END
ELSE
BEGIN
    PRINT 'staging schema already exists.';
END
GO

-- ── CREATE ANALYTICS SCHEMA ────────────────────────────────
-- Holds cleaned star-schema tables (dim + fact + ML output).
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'analytics')
BEGIN
    EXEC('CREATE SCHEMA analytics');
    PRINT 'analytics schema created.';
END
ELSE
BEGIN
    PRINT 'analytics schema already exists.';
END
GO

-- ── FINAL CONFIRMATION ─────────────────────────────────────
SELECT name AS schema_name
FROM sys.schemas
WHERE name IN ('staging', 'analytics')
ORDER BY name;
-- EXPECTED OUTPUT: 2 rows — analytics, staging
GO

PRINT '========================================';
PRINT 'FILE 02 COMPLETE.';
PRINT 'Next: run 02_staging_load.sql (File 03).';
PRINT '========================================';
GO

-- [TROUBLESHOOT]
-- ERROR 1: "Login failed for user"
--   → In SSMS connect dialog, change Authentication to
--     "Windows Authentication" and leave username/password blank.
--     Click Connect.
--
-- ERROR 2: "CREATE DATABASE permission denied in database 'master'"
--   → Right-click SSMS icon in Start menu → Run as Administrator.
--     Reconnect. Re-run script.
--
-- ERROR 3: "RetailDW" does not appear after script ran
--   → Right-click "Databases" folder in Object Explorer → Refresh.
--     Wait 5 seconds. If still missing, press F5 with focus on
--     Object Explorer.
--
-- ERROR 4: "CREATE SCHEMA must be the only statement in the batch"
--   → You removed the EXEC('CREATE SCHEMA ...') wrapper. Restore
--     it — wrapper allows the statement inside an IF block.
