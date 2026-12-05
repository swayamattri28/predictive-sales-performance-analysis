

USE RetailDW;
GO


IF OBJECT_ID('analytics.fact_orders', 'U') IS NOT NULL DROP TABLE analytics.fact_orders;
IF OBJECT_ID('analytics.ml_forecast_output', 'U') IS NOT NULL DROP TABLE analytics.ml_forecast_output;
IF OBJECT_ID('analytics.dim_customer', 'U') IS NOT NULL DROP TABLE analytics.dim_customer;
IF OBJECT_ID('analytics.dim_product', 'U') IS NOT NULL DROP TABLE analytics.dim_product;
IF OBJECT_ID('analytics.dim_region', 'U') IS NOT NULL DROP TABLE analytics.dim_region;
IF OBJECT_ID('analytics.dim_date', 'U') IS NOT NULL DROP TABLE analytics.dim_date;
GO

-- ── DIM_DATE ───────────────────────────────────────────────
CREATE TABLE analytics.dim_date (
    date_key       INT          NOT NULL PRIMARY KEY,  -- YYYYMMDD
    full_date      DATE         NOT NULL,
    [year]         INT          NOT NULL,
    [quarter]      INT          NOT NULL,
    month_num      INT          NOT NULL,
    month_name     NVARCHAR(20) NOT NULL,
    is_weekend     BIT          NOT NULL
);
PRINT 'analytics.dim_date created.';
GO

-- ── DIM_REGION ─────────────────────────────────────────────
CREATE TABLE analytics.dim_region (
    region_key   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    region_name  NVARCHAR(50)  NOT NULL UNIQUE,
    country      NVARCHAR(50)  NOT NULL
);
PRINT 'analytics.dim_region created.';
GO

-- ── DIM_CUSTOMER ───────────────────────────────────────────
CREATE TABLE analytics.dim_customer (
    customer_key  INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    customer_id   NVARCHAR(20)  NOT NULL UNIQUE,
    customer_name NVARCHAR(100) NOT NULL,
    segment       NVARCHAR(50)  NULL,
    city          NVARCHAR(100) NULL,
    [state]       NVARCHAR(100) NULL,
    postal_code   NVARCHAR(20)  NULL
);
PRINT 'analytics.dim_customer created.';
GO

-- ── DIM_PRODUCT ────────────────────────────────────────────
CREATE TABLE analytics.dim_product (
    product_key   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    product_id    NVARCHAR(30)  NOT NULL UNIQUE,
    product_name  NVARCHAR(300) NULL,
    category      NVARCHAR(50)  NULL,
    sub_category  NVARCHAR(50)  NULL
);
PRINT 'analytics.dim_product created.';
GO

-- ── FACT_ORDERS ────────────────────────────────────────────
-- Computed columns must reference columns defined ABOVE them.
CREATE TABLE analytics.fact_orders (
    order_line_key   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    order_id         NVARCHAR(30)   NOT NULL,
    order_date_key   INT            NOT NULL,
    ship_date_key    INT            NOT NULL,
    customer_key     INT            NOT NULL,
    product_key      INT            NOT NULL,
    region_key       INT            NOT NULL,
    ship_mode        NVARCHAR(50)   NULL,
    quantity         INT            NOT NULL DEFAULT 0,
    discount         DECIMAL(5,4)   NOT NULL DEFAULT 0,
    sales            DECIMAL(12,2)  NOT NULL DEFAULT 0,
    profit           DECIMAL(12,2)  NOT NULL DEFAULT 0,
    profit_margin    AS (CASE WHEN sales = 0 THEN 0 ELSE profit / sales END) PERSISTED,
    sales_after_discount AS (sales * (1 - discount)) PERSISTED,
    CONSTRAINT FK_fact_order_date  FOREIGN KEY (order_date_key) REFERENCES analytics.dim_date(date_key),
    CONSTRAINT FK_fact_ship_date   FOREIGN KEY (ship_date_key)  REFERENCES analytics.dim_date(date_key),
    CONSTRAINT FK_fact_customer    FOREIGN KEY (customer_key)   REFERENCES analytics.dim_customer(customer_key),
    CONSTRAINT FK_fact_product     FOREIGN KEY (product_key)    REFERENCES analytics.dim_product(product_key),
    CONSTRAINT FK_fact_region      FOREIGN KEY (region_key)     REFERENCES analytics.dim_region(region_key)
);
PRINT 'analytics.fact_orders created.';
GO

-- ── ML_FORECAST_OUTPUT ─────────────────────────────────────
-- Holds Python predictions for the next 3 months per category.
CREATE TABLE analytics.ml_forecast_output (
    forecast_key       INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    forecast_month     DATE          NOT NULL,
    category           NVARCHAR(50)  NOT NULL,
    model_name         NVARCHAR(50)  NOT NULL,
    predicted_sales    DECIMAL(12,2) NOT NULL,
    predicted_profit   DECIMAL(12,2) NOT NULL,
    created_at         DATETIME      NOT NULL DEFAULT GETDATE()
);
PRINT 'analytics.ml_forecast_output created.';
GO

-- ── VERIFICATION ───────────────────────────────────────────
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA IN ('staging', 'analytics')
  AND TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_SCHEMA, TABLE_NAME;

