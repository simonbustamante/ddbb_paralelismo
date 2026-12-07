-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa GOLD · Dimensiones del modelo estrella
-- Grano de cada dimensión indicado en el comentario. Ninguna FK de la fact
-- queda en NULL: los valores faltantes se representan con 'sin dato'.
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS gold;
DROP TABLE IF EXISTS gold.fact_publicacion;
DROP TABLE IF EXISTS gold.dim_fecha, gold.dim_ubicacion, gold.dim_vehiculo,
                     gold.dim_especificacion, gold.dim_condicion;

-- Un día calendario
CREATE TABLE gold.dim_fecha (
  fecha_key      INTEGER  PRIMARY KEY,               -- AAAAMMDD
  fecha          DATE     NOT NULL UNIQUE,
  anio           SMALLINT NOT NULL,
  mes            SMALLINT NOT NULL CHECK (mes BETWEEN 1 AND 12),
  nombre_mes     TEXT     NOT NULL,
  dia            SMALLINT NOT NULL CHECK (dia BETWEEN 1 AND 31),
  dia_semana     SMALLINT NOT NULL CHECK (dia_semana BETWEEN 1 AND 7),  -- 1 = lunes
  nombre_dia     TEXT     NOT NULL,
  semana_iso     SMALLINT NOT NULL,
  es_fin_semana  BOOLEAN  NOT NULL
);

-- Un sitio regional de Craigslist dentro de un estado
-- (21 regiones tienen el mismo nombre en dos estados, ej. columbus GA/OH)
CREATE TABLE gold.dim_ubicacion (
  ubicacion_key  SERIAL   PRIMARY KEY,
  estado         CHAR(2)  NOT NULL,
  nombre_estado  TEXT     NOT NULL,
  region         TEXT     NOT NULL,
  region_url     TEXT     NOT NULL,
  CONSTRAINT uq_ubicacion UNIQUE (estado, region_url),
  CONSTRAINT ck_estado CHECK (estado ~ '^[A-Z]{2}$')
);

-- Un vehículo genérico: fabricante + línea de modelo + año del modelo
CREATE TABLE gold.dim_vehiculo (
  vehiculo_key   SERIAL   PRIMARY KEY,
  fabricante     TEXT     NOT NULL,
  linea_modelo   TEXT     NOT NULL,
  anio_modelo    SMALLINT NOT NULL CHECK (anio_modelo BETWEEN 1900 AND 2022),
  CONSTRAINT uq_vehiculo UNIQUE (fabricante, linea_modelo, anio_modelo)
);

-- Combinación de características técnicas (dimensión "junk")
CREATE TABLE gold.dim_especificacion (
  especificacion_key SERIAL PRIMARY KEY,
  tipo           TEXT     NOT NULL,
  combustible    TEXT     NOT NULL,
  transmision    TEXT     NOT NULL,
  traccion       TEXT     NOT NULL,
  tamano         TEXT     NOT NULL,
  cilindros      SMALLINT CHECK (cilindros BETWEEN 3 AND 12),   -- NULL = sin dato u 'other'
  color          TEXT     NOT NULL,
  CONSTRAINT uq_especificacion UNIQUE NULLS NOT DISTINCT
             (tipo, combustible, transmision, traccion, tamano, cilindros, color)
);

-- Estado físico y legal del vehículo
CREATE TABLE gold.dim_condicion (
  condicion_key  SERIAL   PRIMARY KEY,
  condicion      TEXT     NOT NULL CHECK (condicion IN
                 ('new','like new','excellent','good','fair','salvage','sin dato')),
  estado_titulo  TEXT     NOT NULL CHECK (estado_titulo IN
                 ('clean','rebuilt','salvage','lien','missing','parts only','sin dato')),
  CONSTRAINT uq_condicion UNIQUE (condicion, estado_titulo)
);
