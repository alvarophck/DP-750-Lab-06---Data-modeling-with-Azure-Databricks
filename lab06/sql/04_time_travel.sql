DESCRIBE HISTORY banking_lab_alvaro.silver.fact_transactions;

SELECT 'VERSION 1' AS origen, transaction_id, amount
FROM banking_lab_alvaro.silver.fact_transactions VERSION AS OF 1 WHERE transaction_id IN ('T003','T007')
UNION ALL
SELECT 'ACTUAL', transaction_id, amount
FROM banking_lab_alvaro.silver.fact_transactions WHERE transaction_id IN ('T003','T007')
ORDER BY origen, transaction_id;

RESTORE TABLE banking_lab_alvaro.silver.fact_transactions TO VERSION AS OF 1;

SELECT transaction_id, customer_id, amount
FROM banking_lab_alvaro.silver.fact_transactions WHERE transaction_id IN ('T003','T007') ORDER BY transaction_id;
