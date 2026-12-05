# FILE 09 — POWERBI_GUIDE.md
**RUN ORDER:** File 9 of 13 | **DEPENDS ON:** Files 02–08 | **TIME:** 45–60 minutes
**Goal:** Build a 4-page interactive dashboard from your `RetailDW` database.

---

## PART A — CONNECT POWER BI TO SQL SERVER

### [MANUAL STEP]
1. Start menu → **Power BI Desktop** → click. Wait for the splash screen to finish.
2. On the welcome window, click **Get Data** (top-left ribbon, looks like a database icon).
3. In the search box on the left of the popup, type **"SQL"** → click **SQL Server** → **Connect**.
4. Fill in:
   - **Server:** `localhost\SQLEXPRESS` (or your exact name from SSMS)
   - **Database (optional):** `RetailDW`
   - **Data Connectivity mode:** **Import** (radio button, do NOT pick DirectQuery)
5. Click **OK**.
6. If a credentials popup appears: pick **Windows** tab → **Use my current credentials** → **Connect**.
7. The **Navigator** opens with a tree of tables on the left. **Tick these 8 boxes**:
   - ☑ `analytics dim_customer`
   - ☑ `analytics dim_date`
   - ☑ `analytics dim_product`
   - ☑ `analytics dim_region`
   - ☑ `analytics fact_orders`
   - ☑ `analytics ml_forecast_output`
   - ☑ `analytics vw_monthly_sales`
   - ☑ `analytics vw_category_profit`
8. Click **Load** (bottom right).
9. Wait for the loading bar. **SUCCESS**: a Fields panel on the right shows all 8 items with table icons.

### [TROUBLESHOOT]
- **`Cannot open database 'RetailDW'`** → spelling-sensitive. Type exactly: `RetailDW` (capital R, capital DW).
- **Tables load but show 0 rows** → ETL did not run. SSMS → run `04_etl_load.sql`. Power BI → Home → **Refresh**.
- **Timeout expired** → SQL Server Browser service stopped. Win+R → `services.msc` → start *SQL Server Browser*.

---

## PART B — DATA MODEL (RELATIONSHIPS)

### [MANUAL STEP — Open Model view]
- On the very-left sidebar there are 3 small icons: Report (chart), Table (grid), **Model (linked dots)**.
- Click the **Model** icon. You will see all 8 tables as boxes you can drag.

### Build these 5 relationships
Power BI may auto-create some — verify each one. Drag from the **first column** to the **second column** to create.

| From (fact side, Many) | To (dim side, One) | Cardinality | Cross-filter | Active? |
|---|---|---|---|---|
| `fact_orders[order_date_key]` | `dim_date[date_key]` | Many → One | Single | ☑ Active |
| `fact_orders[ship_date_key]`  | `dim_date[date_key]` | Many → One | Single | ☐ **Inactive** (duplicate role) |
| `fact_orders[customer_key]`   | `dim_customer[customer_key]` | Many → One | Single | ☑ Active |
| `fact_orders[product_key]`    | `dim_product[product_key]`   | Many → One | Single | ☑ Active |
| `fact_orders[region_key]`     | `dim_region[region_key]`     | Many → One | Single | ☑ Active |

To edit a relationship: **double-click the line connecting two tables** → tick "Make this relationship active" or change Cardinality. The ship_date relationship must be **inactive** so default time-intelligence uses order_date.

---

## PART C — DAX MEASURES (8 measures)

### [MANUAL STEP — Create a measure]
1. Click the **Report** icon (top-most on left sidebar).
2. In the right-side **Fields** panel, find `fact_orders` → right-click → **New measure**.
3. The formula bar at the top shows `Measure = `. Delete `Measure` and paste the DAX from below.
4. Press **Enter** (or the checkmark). The measure appears with a small calculator icon.
5. Repeat for all 8 measures.

### Measure 1 — Total Sales
```DAX
-- VERIFICATION 1: SUM of sales column. Correct.
-- VERIFICATION 2: References fact_orders[sales]. Correct.
-- VERIFICATION 3: No filter context broken. Correct.
Total Sales = SUM ( fact_orders[sales] )
```

### Measure 2 — Total Profit
```DAX
Total Profit = SUM ( fact_orders[profit] )
```

### Measure 3 — Profit Margin %
```DAX
-- VERIFICATION: DIVIDE returns BLANK on zero (no #DIV/0). Correct.
Profit Margin % =
DIVIDE ( [Total Profit], [Total Sales], 0 ) * 100
```

### Measure 4 — Total Orders
```DAX
Total Orders = DISTINCTCOUNT ( fact_orders[order_id] )
```

### Measure 5 — Avg Order Value
```DAX
Avg Order Value = DIVIDE ( [Total Sales], [Total Orders], 0 )
```

### Measure 6 — YoY Sales Growth %
```DAX
-- VERIFICATION 1: SAMEPERIODLASTYEAR shifts dim_date by 1 year. Correct.
-- VERIFICATION 2: Will return BLANK for 2014 (no prior year). Correct.
-- VERIFICATION 3: Requires active relationship fact_orders → dim_date.
YoY Sales Growth % =
VAR prevYear =
    CALCULATE ( [Total Sales],
        SAMEPERIODLASTYEAR ( dim_date[full_date] ) )
RETURN
    DIVIDE ( [Total Sales] - prevYear, prevYear ) * 100
```

### Measure 7 — Rolling 3M Avg Sales
```DAX
Rolling 3M Avg Sales =
CALCULATE (
    AVERAGEX (
        VALUES ( dim_date[full_date] ),
        [Total Sales]
    ),
    DATESINPERIOD ( dim_date[full_date],
                    MAX ( dim_date[full_date] ), -3, MONTH )
)
```

### Measure 8 — Cumulative Sales
```DAX
Cumulative Sales =
CALCULATE (
    [Total Sales],
    FILTER ( ALLSELECTED ( dim_date[full_date] ),
             dim_date[full_date] <= MAX ( dim_date[full_date] ) )
)
```

---

## PART D — PAGE 1: EXECUTIVE OVERVIEW

### Layout (top → bottom)
**Row 1 — KPI cards (4 cards)**
For each: in Visualizations pane click the **Card** visual → drag a measure into the **Fields** well.
- Card 1: `Total Sales` — title "Total Sales (USD)"
- Card 2: `Total Profit` — title "Total Profit (USD)"
- Card 3: `Profit Margin %` — formatting → 1 decimal, "%" suffix
- Card 4: `Total Orders` — title "Unique Orders"

**Row 2 — Time series + map**
- **Line chart**: Axis = `dim_date[full_date]` (Hierarchy → keep Year, Quarter, Month). Values = `Total Sales`, `Total Profit`. Title: "Sales & Profit Over Time".
- **Filled Map**: Location = `dim_customer[state]`. Color saturation = `Total Sales`. Tooltips = `Total Profit`. *(See Troubleshoot E2 if blank.)*

**Row 3 — Slicers (3)**
- Slicer 1: Field = `dim_date[year]` — Format: **Tile** style.
- Slicer 2: Field = `dim_region[region_name]` — Tile style.
- Slicer 3: Field = `dim_product[category]` — Dropdown style.

**Colors:** Brand palette → File → Options → Theme: pick **Solar** or use these hex codes via **View → Themes → Customize current theme**:
- Primary: `#1f4e79` (deep blue) | Accent: `#2ca02c` (green) | Warning: `#d62728` (red) | Background: `#f7f7f7`.

---

## PART E — PAGE 2: CATEGORY DEEP DIVE

- **Bar chart** (clustered): Axis = `dim_product[sub_category]`, Values = `Total Profit`, Legend = `dim_product[category]`. Title: "Profit by Sub-Category".
- **Treemap**: Group = `dim_product[category]`, Details = `dim_product[sub_category]`, Values = `Total Sales`.
- **Matrix table**: Rows = `dim_product[category]`, `dim_product[sub_category]`. Values = `Total Sales`, `Total Profit`, `Profit Margin %`. Format → conditional formatting → **Background color** on Profit Margin (red < 0, green ≥ 0).
- **Slicer**: `dim_date[year]` (Tile).

---

## PART F — PAGE 3: REGIONAL & SEGMENT PERFORMANCE

- **Stacked column chart**: Axis = `dim_region[region_name]`. Legend = `dim_customer[segment]`. Values = `Total Sales`. Title: "Sales by Region & Segment".
- **Donut chart**: Legend = `dim_customer[segment]`. Values = `Total Profit`.
- **Table**: Columns = `dim_customer[state]`, `Total Sales`, `Total Profit`, `Profit Margin %`. Sort by Total Sales desc.
- **Card**: `Avg Order Value`.
- **Slicers**: Year (Tile), Region (Dropdown).

---

## PART G — PAGE 4: ML FORECAST (the WOW page)

- **Title text box**: "3-Month Sales & Profit Forecast — Random Forest Model"
- **Line and clustered column chart**:
  - Shared Axis: `ml_forecast_output[forecast_month]`
  - Column values: `predicted_sales`
  - Line values: `predicted_profit`
  - Legend (column): `ml_forecast_output[category]`
- **Matrix**: Rows = `category`, Columns = `forecast_month`, Values = `predicted_sales`. Format: data bars on values.
- **Card**: SUM of `predicted_sales` — title "Total Forecasted Sales (Next 3M)".
- **Card**: SUM of `predicted_profit` — title "Total Forecasted Profit (Next 3M)".
- **Text annotation**:
  > "Forecast generated by Random Forest (300 trees, max depth 12) trained on 2014–latest. Rolling lag features used. Model R² = [paste from model_metrics.xlsx]."

---

## PART H — SAVE, EXPORT, SCREENSHOT

### Save the report
1. **File → Save As** → navigate to `C:\SuperstoreProject\` → filename `Superstore_Dashboard.pbix` → Save.

### Export to PDF
1. **File → Export → Export to PDF**.
2. Power BI runs through every page and saves the PDF next to the .pbix file.

### Screenshots (one per page)
1. Click on a page tab (bottom of the screen).
2. Press **Windows + Shift + S** → drag a rectangle around the dashboard area.
3. The snip is in your clipboard. Open **Paint** → Ctrl+V → File → Save As PNG → name e.g. `dashboard_page1.png` in `C:\SuperstoreProject\`.
4. Repeat for pages 2, 3, 4.

---

## [TROUBLESHOOT — Power BI]

- **E1: "Circular dependency detected"** in DAX → you wrote a measure that references itself. Delete it, recreate carefully. Check you're under the right table when right-clicking.
- **E2: Map visual is blank** → click `dim_customer[state]` in Fields → **Column tools** ribbon → **Data category** → **State or Province**. Re-add to the map.
- **E3: YoY shows blank for 2014 data** → expected behaviour. Set Year slicer to 2015+.
- **E4: Forecast page shows nothing** → run the Jupyter notebook (Section 8). Then in Power BI: Home → **Refresh**.
- **E5: Visuals show "There's a problem with this visual"** → 95% of the time a relationship is missing. Open Model view, inspect the 5 relationships in Part B.
- **E6: After SQL changes, Power BI doesn't show new data** → Home → Refresh. If "credentials" prompt appears, pick Windows → use current credentials → Connect.
