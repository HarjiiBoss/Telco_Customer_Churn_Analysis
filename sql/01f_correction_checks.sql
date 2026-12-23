-- Project 7: Telco Customer Churn Analysis
-- Phase 1F: Correction checks (added December 2026)
-- Purpose: evidence for the corrections listed in README -> Corrections, 23 December 2026.
--          These queries add to the July 2026 analysis; no earlier query was changed.
-- Run after 00_setup.sql. Export each result to data/ under the file name in its heading.

USE telco_churn;

-- Query 1: Share of monthly charges among customers who stayed
-- Export: data/remaining_revenue_by_segment.csv
-- The July concentration queries (01d_risk.sql) include customers who had already left.
-- This one keeps only Churn = 'No', so it shows what the remaining revenue depends on.
WITH stayed AS (
    SELECT * FROM customers WHERE Churn = 'No'
),
segments AS (
    SELECT 1 AS sort_no, 'Contract' AS segment_type, Contract AS segment, MonthlyCharges FROM stayed
    UNION ALL
    SELECT 2, 'Internet service', InternetService, MonthlyCharges FROM stayed
    UNION ALL
    SELECT 3, 'High-risk profile',
           CASE WHEN Contract = 'Month-to-month' AND MonthlyCharges > 70 AND tenure < 12
                THEN 'High risk' ELSE 'Standard' END,
           MonthlyCharges
    FROM stayed
)
SELECT
    segment_type,
    segment,
    COUNT(*) AS customers,
    -- each segment type covers every remaining customer, so shares are taken within the type
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY segment_type) * 100, 2) AS customer_share_pct,
    ROUND(SUM(MonthlyCharges), 2) AS monthly_revenue,
    ROUND(SUM(MonthlyCharges) / SUM(SUM(MonthlyCharges)) OVER (PARTITION BY segment_type) * 100, 2) AS revenue_share_pct
FROM segments
GROUP BY sort_no, segment_type, segment
ORDER BY sort_no, revenue_share_pct DESC;

-- Query 2: Charges lost in each segment, from the segment's own churned customers
-- Export: data/annual_loss_by_segment.csv
-- The workbook used the overall average charge of churned customers (74.44) for every segment.
-- The rows are in the same order as the Churn_Analysis sheet.
WITH left_customers AS (
    SELECT * FROM customers WHERE Churn = 'Yes'
),
segments AS (
    SELECT 1 AS sort_no, 'Contract' AS segment_type, Contract AS segment, MonthlyCharges FROM left_customers
    UNION ALL
    SELECT 2, 'Tenure band',
           CASE WHEN tenure BETWEEN 0 AND 12 THEN '0-12 months'
                WHEN tenure BETWEEN 13 AND 36 THEN '13-36 months'
                ELSE '37+ months' END,
           MonthlyCharges
    FROM left_customers
    UNION ALL
    SELECT 3, 'Internet service', InternetService, MonthlyCharges FROM left_customers
    UNION ALL
    SELECT 4, 'Payment method', PaymentMethod, MonthlyCharges FROM left_customers
)
SELECT
    segment_type,
    segment,
    COUNT(*) AS churned,
    ROUND(AVG(MonthlyCharges), 2) AS avg_monthly_charge,
    ROUND(SUM(MonthlyCharges), 2) AS monthly_charges_lost,
    ROUND(SUM(MonthlyCharges) * 12, 2) AS annual_charges_lost
FROM segments
GROUP BY sort_no, segment_type, segment
ORDER BY sort_no, churned DESC;

-- Query 3: Charges paid to date, by contract and by churn status, within tenure bands
-- Export: data/charges_paid_by_tenure.csv
-- Tests whether longer contracts are worth more, or whether those customers have stayed longer.
-- AVG ignores the 11 customers with no TotalCharges; COUNT(TotalCharges) leaves them out too.
WITH banded AS (
    SELECT
        Contract, Churn, tenure, TotalCharges,
        CASE WHEN tenure BETWEEN 0 AND 12 THEN '0-12 months'
             WHEN tenure BETWEEN 13 AND 36 THEN '13-36 months'
             ELSE '37+ months' END AS tenure_band
    FROM customers
),
grouped AS (
    SELECT 1 AS sort_no, 'Contract' AS group_type, Contract AS group_name, 'All' AS tenure_band, tenure, TotalCharges FROM banded
    UNION ALL
    SELECT 1, 'Contract', Contract, tenure_band, tenure, TotalCharges FROM banded
    UNION ALL
    SELECT 2, 'Churn', Churn, 'All', tenure, TotalCharges FROM banded
)
SELECT
    group_type,
    group_name,
    tenure_band,
    COUNT(*) AS customers,
    COUNT(TotalCharges) AS customers_with_total,
    ROUND(AVG(tenure), 1) AS avg_tenure_months,
    ROUND(AVG(TotalCharges), 2) AS avg_total_charges
FROM grouped
GROUP BY sort_no, group_type, group_name, tenure_band
ORDER BY sort_no, tenure_band = 'All' DESC, tenure_band, group_name;

-- Query 4: Who are the customers with no TotalCharges?
-- Export: data/blank_total_charges.csv
-- The charter assumed they were new customers with no completed month.
SELECT tenure, Contract, Churn, COUNT(*) AS customers
FROM customers
WHERE TotalCharges IS NULL
GROUP BY tenure, Contract, Churn
ORDER BY Contract;

-- Query 5: Churn by internet service within contract type
-- Export: data/churn_by_service_and_contract.csv
-- Fibre customers are more often month-to-month, so contract could explain part of
-- fibre's higher churn. Comparing services within one contract type removes that part.
SELECT
    InternetService,
    Contract,
    COUNT(*) AS customers,
    -- share of each service's customers on this contract
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY InternetService), 2) AS service_share_pct,
    SUM(CASE WHEN Churn = 'Yes' THEN 1 ELSE 0 END) AS churned,
    ROUND(SUM(CASE WHEN Churn = 'Yes' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) AS churn_rate_pct
FROM customers
GROUP BY InternetService, Contract
ORDER BY InternetService, customers DESC;


