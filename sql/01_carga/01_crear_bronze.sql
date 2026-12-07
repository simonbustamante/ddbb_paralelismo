-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa BRONZE
-- Copia fiel del CSV crudo (vehicles.csv, 1.45 GB, 426,880 filas, 26 columnas).
-- Todas las columnas como TEXT: se carga tal cual, sin perder ningún valor;
-- la conversión de tipos y la limpieza se hacen en la capa silver.
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS bronze;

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
COMMENT ON TABLE bronze.vehiculos_raw IS 'Craigslist Cars & Trucks (Kaggle, Austin Reese) - copia cruda de vehicles.csv';
