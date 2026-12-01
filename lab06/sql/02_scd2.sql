-- Carga inicial (8 clientes, valid_from 2024-01-01)
INSERT INTO banking_lab_alvaro.silver.dim_customer
  (customer_id, full_name, email, city, account_segment, account_type, valid_from, valid_to, is_current)
VALUES
  ('C001','Oliver Hughes','oliver.hughes@mail.co.uk','Bristol','Standard','Current',DATE'2024-01-01',NULL,true),
  ('C002','Amelia Clarke','amelia.clarke@mail.co.uk','Leeds','Premium','Savings',DATE'2024-01-01',NULL,true),
  ('C003','Harry Patel','harry.patel@mail.co.uk','Birmingham','Standard','Current',DATE'2024-01-01',NULL,true),
  ('C004','Isla Murray','isla.murray@mail.co.uk','Glasgow','Standard','Savings',DATE'2024-01-01',NULL,true),
  ('C005','Jack Evans','jack.evans@mail.co.uk','Cardiff','Premium','Current',DATE'2024-01-01',NULL,true),
  ('C006','Sophie Taylor','sophie.taylor@mail.co.uk','London','Private','Current',DATE'2024-01-01',NULL,true),
  ('C007','Noah Williams','noah.williams@mail.co.uk','Liverpool','Standard','Current',DATE'2024-01-01',NULL,true),
  ('C008','Grace Walker','grace.walker@mail.co.uk','Newcastle','Premium','Savings',DATE'2024-01-01',NULL,true);

-- Cambios del 2025-06-01
CREATE OR REPLACE TEMP VIEW customer_updates AS
SELECT * FROM VALUES
  ('C001','Oliver Hughes','oliver.hughes@mail.co.uk','Manchester','Standard','Current',DATE'2025-06-01'),
  ('C002','Amelia Clarke','amelia.clarke@mail.co.uk','Edinburgh','Premium','Savings',DATE'2025-06-01'),
  ('C003','Harry Patel','harry.patel@mail.co.uk','Birmingham','Premium','Current',DATE'2025-06-01'),
  ('C004','Isla Murray','isla.murray@newmail.co.uk','Glasgow','Standard','Savings',DATE'2025-06-01'),
  ('C009','Lucy Roberts','lucy.roberts@mail.co.uk','Brighton','Standard','Current',DATE'2025-06-01')
AS t(customer_id, full_name, email, city, account_segment, account_type, change_date);

-- Paso 1: cerrar versiones vigentes con cambios en atributos historizados; email se sobrescribe (Tipo 1)
MERGE INTO banking_lab_alvaro.silver.dim_customer AS t
USING customer_updates AS s
ON t.customer_id = s.customer_id AND t.is_current = true
WHEN MATCHED AND (t.city <> s.city OR t.account_segment <> s.account_segment OR t.account_type <> s.account_type)
  THEN UPDATE SET t.valid_to = s.change_date, t.is_current = false
WHEN MATCHED AND t.email <> s.email
  THEN UPDATE SET t.email = s.email;

-- Paso 2: insertar nuevas versiones y clientes nuevos
INSERT INTO banking_lab_alvaro.silver.dim_customer
  (customer_id, full_name, email, city, account_segment, account_type, valid_from, valid_to, is_current)
SELECT s.customer_id, s.full_name, s.email, s.city, s.account_segment, s.account_type,
       s.change_date, CAST(NULL AS DATE), true
FROM customer_updates s
WHERE NOT EXISTS (
  SELECT 1 FROM banking_lab_alvaro.silver.dim_customer t
  WHERE t.customer_id = s.customer_id AND t.is_current = true);

-- Historial de un cliente
SELECT customer_id, city, account_segment, valid_from, valid_to, is_current
FROM banking_lab_alvaro.silver.dim_customer WHERE customer_id = 'C001' ORDER BY valid_from;

-- Point-in-time: perfil vigente el 2025-03-15
SELECT customer_id, full_name, city, account_segment, valid_from, valid_to
FROM banking_lab_alvaro.silver.dim_customer
WHERE valid_from <= DATE'2025-03-15' AND (valid_to IS NULL OR valid_to > DATE'2025-03-15')
ORDER BY customer_id;
