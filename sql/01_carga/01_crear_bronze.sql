-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa BRONZE
-- Copia fiel del CSV crudo (vehicles.csv, 1.45 GB, 426,880 filas, 26 columnas).
-- Todas las columnas como TEXT: se carga tal cual, sin perder ningún valor;
-- la conversión de tipos y la limpieza se hacen en la capa silver.
--
-- Resumen del paso a paso:
--   Paso 0  Crear el esquema bronze.
--   Paso 1  Crear la tabla cruda con las 26 columnas del CSV, todas TEXT.
--   Paso 2  Documentar el origen de la tabla.
--   La carga del CSV no está en este archivo: la hace scripts/cargar_postgres.sh
--   con \copy bronze.vehiculos_raw FROM STDIN WITH (FORMAT csv, HEADER true).
-- =====================================================================
-- Paso 0 · Esquema bronze (una capa = un esquema).
CREATE SCHEMA IF NOT EXISTS bronze;

-- Paso 1 · Tabla cruda. El DROP permite volver a cargar desde cero.
--          Los nombres de columna son los del CSV, en inglés y en el mismo orden,
--          para que \copy los asigne por posición. TEXT acepta cualquier valor
--          (precios como "llamar", fechas con zona horaria, descripciones con
--          saltos de línea), así que la carga nunca falla por formato.
DROP TABLE IF EXISTS bronze.vehiculos_raw;
CREATE TABLE bronze.vehiculos_raw (
  id           TEXT, url          TEXT, region       TEXT, region_url   TEXT,
  price        TEXT, year         TEXT, manufacturer TEXT, model        TEXT,
  condition    TEXT, cylinders    TEXT, fuel         TEXT, odometer     TEXT,
  title_status TEXT, transmission TEXT, vin          TEXT, drive        TEXT,
  size         TEXT, type         TEXT, paint_color  TEXT, image_url    TEXT,
  description  TEXT, county       TEXT, state        TEXT, lat          TEXT,
  long         TEXT, posting_date TEXT
);
-- Paso 2 · Comentario de la tabla en el catálogo: de dónde vienen los datos.
COMMENT ON TABLE bronze.vehiculos_raw IS 'Craigslist Cars & Trucks (Kaggle, Austin Reese) - copia cruda de vehicles.csv';
