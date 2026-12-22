-- Run in SQL Server Management Studio as a login permitted to create databases.
IF DB_ID(N'NYC311_Final_BI') IS NULL
    EXEC(N'CREATE DATABASE [NYC311_Final_BI]');
GO
USE [NYC311_Final_BI];
GO
IF SCHEMA_ID(N'stg') IS NULL EXEC(N'CREATE SCHEMA stg');
GO
IF OBJECT_ID(N'stg.Request', N'U') IS NULL
CREATE TABLE stg.Request (
    unique_key nvarchar(20) NULL,
    created_date nvarchar(40) NULL,
    closed_date nvarchar(40) NULL,
    agency nvarchar(100) NULL,
    complaint_type nvarchar(250) NULL,
    borough nvarchar(100) NULL,
    status nvarchar(100) NULL,
    borough_norm nvarchar(100) NULL
);
GO
-- SSIS writes all seven source fields and UPPER(TRIM(borough)) to borough_norm.
-- Check after the SSIS package has completed.
SELECT COUNT_BIG(*) AS StageRows,
       COUNT_BIG(DISTINCT unique_key) AS DistinctKeys
FROM stg.Request;
GO
