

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

    
SELECT name AS schema_name
FROM sys.schemas
WHERE name IN ('staging', 'analytics')
ORDER BY name;

GO



