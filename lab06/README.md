# Lab 06: Diseño e implementación de modelado de datos con Azure Databricks

Alumno: Álvaro García-Quismondo Lizana
Workspace: adb-dp750 (Azure Databricks Premium, France Central), computación Serverless
Fecha de realización: 1 de diciembre de 2026

El código está en la carpeta `sql/` y las capturas en `img/`. Todo se ejecutó en un notebook nuevo del workspace.

## Nota sobre el nombre del catálogo

El enunciado usa el catálogo `banking_lab`. En el metastore compartido del tenant ya existía un catálogo con ese nombre que no es mío: `CREATE CATALOG IF NOT EXISTS banking_lab` respondió OK, pero la siguiente sentencia falló con `PERMISSION_DENIED: User does not have USE CATALOG on Catalog 'banking_lab'`. Como no puedo usarlo, trabajé con un catálogo propio, `banking_lab_alvaro`, siguiendo el mismo criterio de sufijo que otros compañeros (por ejemplo `banking_lab_csalguero`). Todo lo demás del laboratorio se mantiene igual, solo cambia ese prefijo en las rutas de las tablas.

## Ejercicio 1: modelo de datos en Unity Catalog

Se crean el catálogo, el esquema `silver` y dos tablas Delta managed:

- `dim_customer`: dimensión SCD Tipo 2 con clave sustituta (`customer_sk`, identity), `valid_from`, `valid_to` e `is_current`. Liquid clustering por `customer_id`.
- `fact_transactions`: hechos de pagos con importe `DECIMAL(18,2)` y moneda por defecto `GBP`. Liquid clustering por `customer_id` y `transaction_date`, que son los campos de filtrado habituales.

Ambas tienen Change Data Feed activado desde la creación (`delta.enableChangeDataFeed = true`).

El primer intento de crear `fact_transactions` falló con `WRONG_COLUMN_DEFAULTS_FOR_DELTA_FEATURE_NOT_ENABLED`, porque un `DEFAULT` en columna exige habilitar la feature de la tabla. Se corrigió añadiendo `'delta.feature.allowColumnDefaults' = 'supported'` a las propiedades.

Código: `sql/01_modelo_datos.sql`

![Tablas creadas](img/01_ejercicio1_tablas_creadas.jpg)

*Figura 1. SHOW TABLES sobre `banking_lab_alvaro.silver` con las dos tablas creadas.*

## Ejercicio 2: SCD Tipo 2 con MERGE

Se cargan ocho clientes (C001 a C008) con `valid_from = 2024-01-01`.

![Carga inicial](img/02_carga_inicial_dim_customer.jpg)

*Figura 2. Dimensión tras la carga inicial: ocho filas, `customer_sk` del 1 al 8.*

Después se aplican cuatro cambios con fecha 2025-06-01:

| Cliente | Cambio | Tratamiento |
|---|---|---|
| C001 | Bristol a Manchester | Nueva versión (Tipo 2) |
| C002 | Leeds a Edinburgh | Nueva versión (Tipo 2) |
| C003 | Segmento Standard a Premium | Nueva versión (Tipo 2) |
| C004 | Solo cambia el email | Sobrescritura (Tipo 1), sin nueva versión |
| C009 | Cliente nuevo | Inserción |

La carga se hace en dos pasos. Un `MERGE` cierra las filas vigentes con cambios en ciudad, segmento o tipo de cuenta (`valid_to = change_date`, `is_current = false`) y actualiza el email directamente cuando es lo único que cambia. Después un `INSERT` añade las versiones nuevas y los clientes nuevos, es decir, los que ya no tienen fila vigente. Un único `MERGE` no puede insertar la versión nueva de una fila que acaba de cerrar, por eso se separa en dos pasos.

Código: `sql/02_scd2.sql`

![Resultado SCD2](img/03_scd2_resultado_dim_customer.jpg)

*Figura 3. Dimensión tras el SCD2: 12 filas (8 iniciales, 3 versiones nuevas y el cliente C009).*

Historial completo de C001:

![Historial de C001](img/04_historial_cliente_C001.jpg)

*Figura 4. C001 tiene dos versiones: Bristol hasta 2025-06-01 (cerrada) y Manchester vigente.*

Consulta point-in-time para el 2025-03-15, anterior a los cambios. La condición es `valid_from <= fecha AND (valid_to IS NULL OR valid_to > fecha)`, con `valid_to` exclusivo.

![Point-in-time](img/05_consulta_point_in_time.jpg)

*Figura 5. Perfil de cada cliente el 2025-03-15: C001 sigue en Bristol, C002 en Leeds y C003 como Standard. C009 todavía no existe.*

Esto es lo que necesita el reporting regulatorio: ver al cliente tal como era cuando se hizo la transacción y no solo su estado actual.

## Ejercicio 3: auditoría con Change Data Feed

Se insertan diez transacciones (T001 a T010) y se aplican dos correcciones de importe: T003 pasa de 999,99 a 99,99 y T007 de 64,30 a 640,00.

![Fact corregida](img/06_fact_transactions_corregida.jpg)

*Figura 6. Tabla de hechos con los importes ya corregidos.*

`table_changes()` devuelve cada cambio con su versión de commit y su tipo (`insert`, `update_preimage`, `update_postimage`). Para T003 y T007 aparece el valor original, el valor anterior a la corrección y el posterior:

![table_changes](img/07_table_changes_auditoria.jpg)

*Figura 7. Registro de auditoría: versión 1 (inserts), versión 2 (corrección de T003) y versión 3 (corrección de T007), con pre y post image de cada una.*

Filtrando por `update_postimage` se obtiene el estado corregido con su marca temporal, útil para el informe de cumplimiento:

![Post-image](img/08_table_changes_postimage.jpg)

*Figura 8. Solo las imágenes posteriores a la modificación, con `_commit_version` y `_commit_timestamp`.*

Código: `sql/03_auditoria_cdf.sql`

## Ejercicio 4: time travel y recuperación

`DESCRIBE HISTORY` muestra todas las versiones de la tabla:

![DESCRIBE HISTORY](img/09_describe_history.jpg)

*Figura 9. Versión 0 (CREATE OR REPLACE TABLE), 1 (WRITE, el insert), 2 y 3 (UPDATE, las correcciones) y 4 (OPTIMIZE, mantenimiento automático).*

Comparación entre la versión 1 (antes de las correcciones) y el estado actual para T003 y T007:

![Time travel](img/10_time_travel_version1.jpg)

*Figura 10. `VERSION AS OF 1` devuelve 999,99 y 64,30; el estado actual devuelve 99,99 y 640,00.*

Después se recupera la versión 1 con `RESTORE TABLE ... TO VERSION AS OF 1`:

![RESTORE](img/11_restore_version1.jpg)

*Figura 11. Tras el RESTORE, T003 vuelve a 999,99 y T007 a 64,30, sin restaurar ninguna copia de seguridad.*

El RESTORE no borra el historial: crea una versión nueva cuyo contenido es el de la versión 1, de modo que la propia restauración también queda auditada.

Código: `sql/04_time_travel.sql`

## Parte de Catalog Explorer: tablas managed y clustering

En Catalog > `banking_lab_alvaro` > `silver` > `dim_customer` > Details:

![dim_customer managed](img/12_explorer_dim_customer_managed.jpg)

*Figura 12. `dim_customer` aparece con Type = MANAGED y Storage location = Default Storage. No se indicó ningún LOCATION al crearla, así que Unity Catalog controla metadatos y ficheros.*

En `fact_transactions`, la pestaña Overview marca con el icono de llave las columnas `customer_id` y `transaction_date`, que son las claves de clustering:

![fact overview](img/13_explorer_fact_overview_clustering.jpg)

*Figura 13. Columnas de clustering de `fact_transactions`.*

La pestaña Details confirma las propiedades Delta:

![fact details](img/14_explorer_fact_details_propiedades.jpg)

*Figura 14. `enableChangeDataFeed = true` y `feature.clustering = supported`, junto con `allowColumnDefaults`, `deletionVectors` y `rowTracking`.*

Diferencias entre tabla managed y external:

| | Managed | External |
|---|---|---|
| Metadatos | Unity Catalog | Unity Catalog |
| Ficheros de datos | Ubicación gestionada por Unity Catalog | Ubicación indicada por el usuario |
| DROP TABLE | Los ficheros se eliminan pasado un periodo de retención | Los ficheros se conservan |
| Optimización automática | Predictive optimization disponible | No disponible |

El OPTIMIZE de la versión 4 en el historial es un ejemplo de ese mantenimiento automático. Para la plataforma de Northbank las tablas managed son la opción adecuada: menos mantenimiento manual y gobierno más simple.

## Resumen de requisitos

| Requisito | Solución | Evidencia |
|---|---|---|
| Perfil del cliente en el momento de la transacción | SCD Tipo 2 con `valid_from`/`valid_to` | Figuras 3 a 5 |
| Consultas rápidas por rango de fechas | Liquid clustering por `customer_id` y `transaction_date` | Figuras 13 y 14 |
| Trazabilidad de modificaciones | Change Data Feed y `table_changes()` | Figuras 7 y 8 |
| Recuperación sin backup | Time travel y RESTORE | Figuras 9 a 11 |

## Incidencias durante la práctica

- El catálogo `banking_lab` ya pertenecía a otro usuario del metastore y no tenía permiso de uso; se usó `banking_lab_alvaro`.
- El `DEFAULT 'GBP'` requirió habilitar `allowColumnDefaults` en la tabla.
- Las celdas 1, 2 y 5 del notebook contienen intentos fallidos (catálogo ajeno, texto duplicado al teclear). Los resultados válidos son los de las celdas posteriores, que son los que recogen las capturas.
