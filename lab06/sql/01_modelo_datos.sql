CREATE CATALOG IF NOT EXISTS banking_lab_alvaro;
CREATE SCHEMA IF NOT EXISTS banking_lab_alvaro.silver;

CREATE OR REPLACE TABLE banking_lab_alvaro.silver.dim_customer (
  customer_sk BIGINT GENERATED ALWAYS AS IDENTITY,
  customer_id STRING NOT NULL,
  full_name STRING,
  email STRING,
  city STRING,
  account_segment STRING,
  account_type STRING,
  valid_from DATE NOT NULL,
  valid_to DATE,
  is_current BOOLEAN NOT NULL
) USING DELTA
CLUSTER BY (customer_id)
TBLPROPERTIES (delta.enableChangeDataFeed = true);

CREATE OR REPLACE TABLE banking_lab_alvaro.silver.fact_transactions (
  transaction_id STRING NOT NULL,
  customer_id STRING NOT NULL,
  transaction_date DATE NOT NULL,
  amount DECIMAL(18,2) NOT NULL,
  currency STRING DEFAULT 'GBP',
  channel STRING,
  merchant STRING
) USING DELTA
CLUSTER BY (customer_id, transaction_date)
TBLPROPERTIES (delta.enableChangeDataFeed = true, 'delta.feature.allowColumnDefaults' = 'supported');

SHOW TABLES IN banking_lab_alvaro.silver;
