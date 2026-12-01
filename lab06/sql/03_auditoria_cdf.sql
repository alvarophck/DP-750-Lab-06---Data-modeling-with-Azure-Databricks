INSERT INTO banking_lab_alvaro.silver.fact_transactions (transaction_id, customer_id, transaction_date, amount, channel, merchant) VALUES
  ('T001','C001',DATE'2025-05-02',45.20,'Card','Tesco'),
  ('T002','C002',DATE'2025-05-03',120.00,'Online','Amazon UK'),
  ('T003','C003',DATE'2025-05-04',999.99,'Card','Currys'),
  ('T004','C004',DATE'2025-05-05',15.75,'Contactless','Costa'),
  ('T005','C005',DATE'2025-05-06',310.40,'Online','John Lewis'),
  ('T006','C006',DATE'2025-05-07',2500.00,'Transfer','Savills'),
  ('T007','C007',DATE'2025-05-08',64.30,'Card','Sainsburys'),
  ('T008','C008',DATE'2025-05-09',89.99,'Online','ASOS'),
  ('T009','C001',DATE'2025-05-10',22.10,'Contactless','Pret'),
  ('T010','C002',DATE'2025-05-11',480.00,'Card','British Gas');

UPDATE banking_lab_alvaro.silver.fact_transactions SET amount = 99.99  WHERE transaction_id = 'T003';
UPDATE banking_lab_alvaro.silver.fact_transactions SET amount = 640.00 WHERE transaction_id = 'T007';

-- Registro de auditoría
SELECT _commit_version, _change_type, transaction_id, customer_id, amount
FROM table_changes('banking_lab_alvaro.silver.fact_transactions', 1)
WHERE _change_type <> 'insert' OR transaction_id IN ('T003','T007')
ORDER BY _commit_version, transaction_id, _change_type;

-- Estado corregido (post-images)
SELECT _commit_version, _commit_timestamp, transaction_id, customer_id, amount AS corrected_amount
FROM table_changes('banking_lab_alvaro.silver.fact_transactions', 1)
WHERE _change_type = 'update_postimage' ORDER BY _commit_version;
