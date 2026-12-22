USE [NYC311_Final_BI];
GO
-- Q1 | LEFT JOIN | How many requests did each borough receive in January 2024?
-- Include dimension members with no requests in the selected period.
SELECT b.Borough, COALESCE(SUM(v.RequestCount), 0) AS Requests
FROM dw.DimBorough b
LEFT JOIN rpt.vRequest v ON v.Borough = b.Borough
    AND v.RequestDate >= '20240101' AND v.RequestDate < '20240201'
GROUP BY b.Borough
ORDER BY Requests DESC;
GO
-- Q2 | Non-correlated subquery | Which complaint types exceeded the mean type volume?
SELECT ComplaintType, SUM(RequestCount) AS Requests
FROM rpt.vRequest
GROUP BY ComplaintType
HAVING SUM(RequestCount) > (
    SELECT AVG(CONVERT(decimal(19,4), t.Requests))
    FROM (SELECT ComplaintType, SUM(RequestCount) AS Requests
          FROM rpt.vRequest GROUP BY ComplaintType) t
)
ORDER BY Requests DESC, ComplaintType;
GO
-- Q3 | Correlated subquery | On which days did each borough exceed its own daily mean?
-- The mean includes active days only.
WITH Daily AS (
    SELECT Borough, RequestDate, SUM(RequestCount) AS Requests
    FROM rpt.vRequest GROUP BY Borough, RequestDate
)
SELECT d.Borough, d.RequestDate, d.Requests
FROM Daily d
WHERE d.Requests > (
    SELECT AVG(CONVERT(decimal(19,4), x.Requests))
    FROM Daily x WHERE x.Borough = d.Borough
)
ORDER BY d.Borough, d.RequestDate;
GO
-- Q4 | Window function | What were the three highest-ranked types in each borough?
WITH Totals AS (
    SELECT Borough, ComplaintType, SUM(RequestCount) AS Requests
    FROM rpt.vRequest GROUP BY Borough, ComplaintType
), Ranked AS (
    SELECT Borough, ComplaintType, Requests,
           DENSE_RANK() OVER (PARTITION BY Borough ORDER BY Requests DESC) AS RankInBorough
    FROM Totals
)
SELECT Borough, ComplaintType, Requests, RankInBorough
FROM Ranked WHERE RankInBorough <= 3
ORDER BY Borough, RankInBorough, ComplaintType;
GO
