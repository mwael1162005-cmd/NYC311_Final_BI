# NYC 311 Service Request Review

## Business case

This project helps NYC 311 service leaders decide which borough and complaint queues to review first. The key measure is the number of unique service requests created during January 2024. High request volume can guide review priority. It does not measure unmet need, repeat reports, service quality, or staffing requirements.

## Source and scope

- Publisher: [NYC Open Data, 311 Service Requests from 2020 to Present](https://data.cityofnewyork.us/d/erm2-nwe9/)
- File: data/raw/nyc311_2024_01.csv
- Period: created_date >= 2024-01-01T00:00:00 and created_date < 2024-02-01T00:00:00
- Selected fields: unique_key, created_date, closed_date, agency, complaint_type, borough, status
- Source extract: 287,253 rows
- Unique request IDs: 287,253
- Invalid or missing creation dates: 0
- Grain: one row per unique_key
- Additive measure: RequestCount = 1

The CSV is the original extract downloaded from the publisher. Its contents were not merged with other files or locally edited. The publisher's table can change over time, so use the supplied extract to reproduce this result.

Exact filtered download URL

https://data.cityofnewyork.us/resource/erm2-nwe9.csv?$select=unique_key,created_date,closed_date,agency,complaint_type,borough,status&$where=created_date%20%3E%3D%20%272024-01-01T00:00:00%27%20AND%20created_date%20%3C%20%272024-02-01T00:00:00%27&$limit=400000&$order=unique_key

## Project structure

- SQL/01_Stage.sql creates a project database and empty staging table.
- SSIS/NYC311_ETL.dtproj contains the main SSIS package and a source verification package.
- SSIS/Load_NYC311_Stage.dtsx reads the CSV, converts fields to Unicode, standardizes borough names, and maps the result into stg.Request.
- SSIS/Verify_Source_Read.dtsx runs the CSV through the same source and transformation components and counts the resulting rows.
- SQL/02_Warehouse.sql builds the date, borough, and problem dimensions, the request fact, the reporting view, and count checks.
- SQL/03_Analysis.sql contains four labeled queries using LEFT JOIN, a non-correlated subquery, a correlated subquery, and DENSE_RANK.
- SQL/04_Validation.sql checks stage, fact, and view counts and lists invalid identifiers, dates, and transforms.
- PowerBI/NYC311.pbip is an editable Power BI project whose single imported table comes from rpt.vRequest.
- Presentation/NYC311_Findings.pptx contains the case, model, source-level findings, ETL flow, recommendation, limitation, and report page.

## Run order and execution record

1. Extract the project to a local folder. Keep the supplied CSV in data/raw.
2. `SQL/01_Stage.sql` created the `NYC311_Final_BI` database and the empty `stg.Request` staging table on the local instance `DESKTOP-C88SCID` using SQL Server Management Studio.
3. `SSIS/NYC311_ETL.dtproj` was opened in Visual Studio with SQL Server Integration Services Projects installed. The NYC 311 CSV connection manager points to the extracted CSV. The Warehouse SQL connection manager uses the `DESKTOP-C88SCID` instance and the `Microsoft OLE DB Driver 19 for SQL Server` provider.
4. `SSIS/Load_NYC311_Stage.dtsx` was executed and completed with success. It read all 287,253 source rows, converted the text fields to Unicode, applied the borough transform, and wrote 287,253 rows into `stg.Request`. The OLE DB destination uses fast-load table access with all eight columns mapped.
5. `SQL/02_Warehouse.sql` then built `dw.DimDate`, `dw.DimBorough`, `dw.DimProblem`, `dw.FactRequest` and `rpt.vRequest` from the staged rows. The script refuses to run on an empty stage, on invalid identifiers or dates, on duplicate request IDs, on a missing borough transform, or when the fact count differs from the stage count.
6. `SQL/04_Validation.sql` returned 287,253 for stage rows, distinct request IDs, fact rows and view rows, and returned zero invalid identifiers, zero invalid dates and zero missing borough transforms.
7. `SQL/03_Analysis.sql` returned the four result sets shown on slide 4 of the presentation.
8. `PowerBI/NYC311_Final_BI.pbix` imports `rpt.vRequest` from `DESKTOP-C88SCID` over a SQL Server connection and shows a borough request-count bar chart for all 287,253 requests.

`stg.Request` must be emptied before the SSIS package is run again, because the OLE DB destination appends rows. Re-running the package on a populated stage doubles every request ID and `02_Warehouse.sql` stops on the duplicate check.

## Findings and recommendation

The supplied source extract contains 287,253 unique requests. Brooklyn recorded 91,108 requests, or 31.7% of the total, compared with 65,518 in Queens. Heat / Hot Water recorded 51,325 requests, or 17.9%. Illegal Parking recorded 41,124, or 14.3%. The two complaint types together account for 32.2% of requests.

Review the Brooklyn Illegal Parking queue and the citywide Heat / Hot Water queue first. Compare request counts with open cases and response times before changing staff assignments.

These figures were checked against the reporting view created in SQL Server. The analysis is descriptive and does not establish service quality or staffing needs.

## Verification status

- The CSV was checked for row count, unique request IDs and valid creation dates: 287,253 rows, 287,253 distinct IDs, zero invalid dates.
- The SSIS package ran end to end and loaded 287,253 rows into `stg.Request`. The execution log reported success and the destination component completed with all rows written.
- `SQL/02_Warehouse.sql` completed with matching stage, fact and view counts of 287,253.
- `SQL/03_Analysis.sql` and `SQL/04_Validation.sql` ran in SSMS. The quality checks returned zero invalid IDs, zero invalid dates and zero missing borough transforms.
- The Power BI report connects to `rpt.vRequest` rather than to the CSV file, so it reports from the warehouse and not from the raw extract.
- The presentation includes a captured Visual Studio screenshot of the package execution on the ETL slide.

To reproduce the result, run `01_Stage.sql`, run `Load_NYC311_Stage.dtsx`, then run `02_Warehouse.sql`, `04_Validation.sql` and `03_Analysis.sql` in that order. The assignment asks for a GitHub repository link; this folder is the local copy that will be uploaded.
