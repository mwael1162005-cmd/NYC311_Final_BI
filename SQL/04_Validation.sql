USE [NYC311_Final_BI];
GO
SELECT
    (SELECT COUNT_BIG(*) FROM stg.Request) AS StageRows,
    (SELECT COUNT_BIG(DISTINCT unique_key) FROM stg.Request) AS UniqueStageRequests,
    (SELECT COUNT_BIG(*) FROM dw.FactRequest) AS FactRows,
    (SELECT COUNT_BIG(*) FROM rpt.vRequest) AS ViewRows,
    (SELECT SUM(CONVERT(bigint, RequestCount)) FROM rpt.vRequest) AS ViewRequestTotal;
GO
SELECT
    SUM(CASE WHEN TRY_CONVERT(bigint, unique_key) IS NULL THEN 1 ELSE 0 END) AS InvalidRequestIDs,
    SUM(CASE WHEN TRY_CONVERT(datetime2(3), created_date, 126) IS NULL THEN 1 ELSE 0 END) AS InvalidCreatedDates,
    SUM(CASE WHEN borough_norm IS NULL THEN 1 ELSE 0 END) AS MissingBoroughTransform
FROM stg.Request;
GO
