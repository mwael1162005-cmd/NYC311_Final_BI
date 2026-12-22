USE [NYC311_Final_BI];
GO
IF SCHEMA_ID(N'dw') IS NULL EXEC(N'CREATE SCHEMA dw');
IF SCHEMA_ID(N'rpt') IS NULL EXEC(N'CREATE SCHEMA rpt');
GO
IF OBJECT_ID(N'dw.DimDate', N'U') IS NULL
CREATE TABLE dw.DimDate (
    DateKey int NOT NULL PRIMARY KEY,
    FullDate date NOT NULL UNIQUE,
    CalendarYear smallint NOT NULL,
    CalendarMonth tinyint NOT NULL,
    YearMonth char(7) NOT NULL
);
IF OBJECT_ID(N'dw.DimBorough', N'U') IS NULL
CREATE TABLE dw.DimBorough (
    BoroughKey int IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Borough nvarchar(100) NOT NULL UNIQUE
);
IF OBJECT_ID(N'dw.DimProblem', N'U') IS NULL
CREATE TABLE dw.DimProblem (
    ProblemKey int IDENTITY(1,1) NOT NULL PRIMARY KEY,
    Agency nvarchar(100) NOT NULL,
    ComplaintType nvarchar(250) NOT NULL,
    CONSTRAINT UQ_DimProblem UNIQUE (Agency, ComplaintType)
);
IF OBJECT_ID(N'dw.FactRequest', N'U') IS NULL
CREATE TABLE dw.FactRequest (
    RequestKey bigint IDENTITY(1,1) NOT NULL PRIMARY KEY,
    SourceRequestID bigint NOT NULL UNIQUE,
    DateKey int NOT NULL REFERENCES dw.DimDate(DateKey),
    BoroughKey int NOT NULL REFERENCES dw.DimBorough(BoroughKey),
    ProblemKey int NOT NULL REFERENCES dw.DimProblem(ProblemKey),
    RequestCount int NOT NULL CHECK (RequestCount = 1)
);
GO
-- Full refresh of this project's warehouse tables. Run after SSIS finishes.
SET XACT_ABORT ON;
IF NOT EXISTS (SELECT 1 FROM stg.Request)
BEGIN
    ;THROW 50001, 'Stage is empty. Run the SSIS import first.', 1;
END
IF EXISTS (SELECT 1 FROM stg.Request WHERE
    TRY_CONVERT(bigint, unique_key) IS NULL OR
    TRY_CONVERT(datetime2(3), created_date, 126) IS NULL)
BEGIN
    ;THROW 50002, 'Invalid request ID or created date in stage.', 1;
END
IF EXISTS (SELECT unique_key FROM stg.Request GROUP BY unique_key HAVING COUNT_BIG(*) > 1)
BEGIN
    ;THROW 50003, 'Duplicate source request IDs in stage.', 1;
END
IF EXISTS (SELECT 1 FROM stg.Request WHERE borough_norm IS NULL)
BEGIN
    ;THROW 50004, 'Missing SSIS borough transformation.', 1;
END
BEGIN TRANSACTION;
DELETE FROM dw.FactRequest;
DELETE FROM dw.DimProblem;
DELETE FROM dw.DimBorough;
DELETE FROM dw.DimDate;
INSERT dw.DimDate (DateKey, FullDate, CalendarYear, CalendarMonth, YearMonth)
SELECT DISTINCT CONVERT(int, CONVERT(char(8), d.CreatedDay, 112)), d.CreatedDay,
       YEAR(d.CreatedDay), MONTH(d.CreatedDay), CONVERT(char(7), d.CreatedDay, 126)
FROM stg.Request s
CROSS APPLY (SELECT CONVERT(date, TRY_CONVERT(datetime2(3), s.created_date, 126)) AS CreatedDay) d;
INSERT dw.DimBorough (Borough)
SELECT DISTINCT COALESCE(NULLIF(LTRIM(RTRIM(borough_norm)), N''), N'UNSPECIFIED')
FROM stg.Request;
INSERT dw.DimProblem (Agency, ComplaintType)
SELECT DISTINCT COALESCE(NULLIF(UPPER(LTRIM(RTRIM(agency))), N''), N'UNSPECIFIED'),
       COALESCE(NULLIF(UPPER(LTRIM(RTRIM(complaint_type))), N''), N'UNSPECIFIED')
FROM stg.Request;
INSERT dw.FactRequest (SourceRequestID, DateKey, BoroughKey, ProblemKey, RequestCount)
SELECT CONVERT(bigint, s.unique_key), d.DateKey, b.BoroughKey, p.ProblemKey, 1
FROM stg.Request s
JOIN dw.DimDate d ON d.FullDate = CONVERT(date, TRY_CONVERT(datetime2(3), s.created_date, 126))
JOIN dw.DimBorough b ON b.Borough = COALESCE(NULLIF(LTRIM(RTRIM(s.borough_norm)), N''), N'UNSPECIFIED')
JOIN dw.DimProblem p ON p.Agency = COALESCE(NULLIF(UPPER(LTRIM(RTRIM(s.agency))), N''), N'UNSPECIFIED')
    AND p.ComplaintType = COALESCE(NULLIF(UPPER(LTRIM(RTRIM(s.complaint_type))), N''), N'UNSPECIFIED');
IF (SELECT COUNT_BIG(*) FROM dw.FactRequest) <> (SELECT COUNT_BIG(*) FROM stg.Request)
BEGIN
    ;THROW 50005, 'Fact and stage counts differ.', 1;
END
COMMIT TRANSACTION;
GO
CREATE OR ALTER VIEW rpt.vRequest AS
SELECT f.SourceRequestID, d.FullDate AS RequestDate, d.YearMonth,
       b.Borough, p.Agency, p.ComplaintType, f.RequestCount
FROM dw.FactRequest f
INNER JOIN dw.DimDate d ON f.DateKey = d.DateKey
INNER JOIN dw.DimBorough b ON f.BoroughKey = b.BoroughKey
INNER JOIN dw.DimProblem p ON f.ProblemKey = p.ProblemKey;
GO
SELECT (SELECT COUNT_BIG(*) FROM stg.Request) AS StageRows,
       (SELECT COUNT_BIG(*) FROM dw.FactRequest) AS FactRows,
       (SELECT COUNT_BIG(*) FROM rpt.vRequest) AS ViewRows,
       (SELECT SUM(CONVERT(bigint, RequestCount)) FROM rpt.vRequest) AS ViewMeasure;
GO
