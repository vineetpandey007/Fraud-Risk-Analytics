-- Fraud Risk Analytics: BigQuery queries (table Fraud.transactions)

-- 1. Overall
SELECT COUNT(*) AS transactions, SUM(is_fraud) AS frauds,
  ROUND(100 * AVG(is_fraud), 2) AS fraud_rate_pct,
  ROUND(SUM(IF(is_fraud = 1, amt, 0))) AS fraud_amount
FROM Fraud.transactions;

-- 2. Categories
SELECT category, COUNT(*) AS transactions, SUM(is_fraud) AS frauds,
  ROUND(100 * AVG(is_fraud), 2) AS fraud_rate_pct,
  ROUND(SUM(IF(is_fraud = 1, amt, 0))) AS fraud_amount,
  ROUND(100 * SUM(IF(is_fraud = 1, amt, 0))
    / SUM(SUM(IF(is_fraud = 1, amt, 0))) OVER (), 1) AS share_pct
FROM Fraud.transactions
GROUP BY category
ORDER BY fraud_amount DESC;

-- 3. Top 20 merchants by fraud amount
WITH m AS (
  SELECT merchant, COUNT(*) AS transactions, SUM(is_fraud) AS frauds,
    ROUND(100 * AVG(is_fraud), 2) AS fraud_rate_pct,
    ROUND(SUM(IF(is_fraud = 1, amt, 0))) AS fraud_amount
  FROM Fraud.transactions
  GROUP BY merchant
  HAVING COUNT(*) >= 500
)
SELECT RANK() OVER (ORDER BY fraud_amount DESC) AS risk_rank, *
FROM m
ORDER BY risk_rank
LIMIT 20;

-- 4a. Weekday and hour
SELECT weekday, hour, COUNT(*) AS transactions, SUM(is_fraud) AS frauds,
  ROUND(100 * AVG(is_fraud), 2) AS fraud_rate_pct
FROM Fraud.transactions
GROUP BY weekday, hour
ORDER BY weekday, hour;

-- 4b. Month
SELECT month, COUNT(*) AS transactions, SUM(is_fraud) AS frauds,
  ROUND(100 * AVG(is_fraud), 2) AS fraud_rate_pct
FROM Fraud.transactions
GROUP BY month
ORDER BY month;

-- 5. Amount, age and state
WITH base AS (
  SELECT is_fraud, age_band, state,
    CASE WHEN amt < 50 THEN '1. Under 50'
         WHEN amt < 200 THEN '2. 50 to under 200'
         WHEN amt < 500 THEN '3. 200 to under 500'
         WHEN amt < 1000 THEN '4. 500 to under 1000'
         ELSE '5. 1000+' END AS amt_band
  FROM Fraud.transactions
),
segments AS (
  SELECT 'Amount' AS dimension, amt_band AS segment, is_fraud FROM base
  UNION ALL SELECT 'Age', age_band, is_fraud FROM base
  UNION ALL SELECT 'State', state, is_fraud FROM base
)
SELECT dimension, segment, COUNT(*) AS transactions, SUM(is_fraud) AS frauds,
  ROUND(100 * AVG(is_fraud), 2) AS fraud_rate_pct
FROM segments
GROUP BY dimension, segment
ORDER BY dimension, fraud_rate_pct DESC;

-- 6. Risk rule testing
WITH flags AS (
  SELECT
    IF(EXTRACT(YEAR FROM txn_time) = 2019, '2019 tune', '2020 test') AS period,
    is_fraud,
    amt >= 200 AS r1,
    (hour >= 22 OR hour <= 3) AND category IN
      ('shopping_net', 'shopping_pos', 'misc_net', 'grocery_pos') AS r2,
    IFNULL(amt_ratio >= 3, FALSE) AS r3,
    txn_count_24h >= 5 AS r4
  FROM Fraud.transactions
),
scored AS (
  SELECT period, is_fraud, rule_name, flagged,
  FROM flags, UNNEST([
    STRUCT('R1 High amount' AS rule_name, r1 AS flagged),
    ('R2 Night + risky category', r2),
    ('R3 3x card average', r3),
    ('R4 5+ earlier txns in 24h', r4),
    ('Combined: any rule', r1 OR r2 OR r3 OR r4),
    ('Combined: 2+ rules',
      CAST(r1 AS INT64) + CAST(r2 AS INT64) + CAST(r3 AS INT64) + CAST(r4 AS INT64) >= 2),
    ('Combined: 3+ rules',
      CAST(r1 AS INT64) + CAST(r2 AS INT64) + CAST(r3 AS INT64) + CAST(r4 AS INT64) >= 3)
  ])
)
SELECT period, rule_name,
  COUNTIF(flagged) AS flagged_txns,
  COUNTIF(flagged AND is_fraud = 1) AS frauds_caught,
  COUNTIF(flagged AND is_fraud = 0) AS false_alarms,
  ROUND(100 * SAFE_DIVIDE(COUNTIF(flagged AND is_fraud = 1), SUM(is_fraud)), 1) AS capture_rate_pct,
  ROUND(100 * SAFE_DIVIDE(COUNTIF(flagged AND is_fraud = 1), COUNTIF(flagged)), 1) AS precision_pct
FROM scored
GROUP BY period, rule_name
ORDER BY period, rule_name;
