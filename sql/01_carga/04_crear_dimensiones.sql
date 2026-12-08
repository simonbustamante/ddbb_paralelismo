-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa GOLD · Dimensiones del modelo estrella
-- Grano de cada dimensión indicado en el comentario. Ninguna FK de la fact
-- queda en NULL: los valores faltantes se representan con 'sin dato'.
--
-- Resumen del paso a paso:
--   Paso 0  Crear el esquema gold y borrar las tablas de una corrida anterior.
--   Pasos 1 a 5  Crear las cinco dimensiones. Cada una tiene:
--     · una clave sustituta (_key) que usa la fact como FK;
--     · una restricción UNIQUE sobre la clave natural (los valores que la
--       identifican), que evita duplicados y sirve para buscar la clave al cargar;
--     · restricciones CHECK con los valores permitidos.
--   Las tablas se llenan en 06_cargar_gold.sql.
-- =====================================================================
-- Paso 0 · Esquema gold. Primero se borra la fact, porque sus FK dependen de las
--          dimensiones: PostgreSQL no deja borrar una tabla referenciada por otra.
CREATE SCHEMA IF NOT EXISTS gold;
DROP TABLE IF EXISTS gold.fact_publicacion;
DROP TABLE IF EXISTS gold.dim_fecha, gold.dim_ubicacion, gold.dim_vehiculo,
                     gold.dim_especificacion, gold.dim_condicion;

-- Paso 1 · dim_fecha. La clave no es SERIAL: es la fecha como número AAAAMMDD
--          (20210405), fácil de leer y de calcular desde la fecha del anuncio.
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

-- Paso 2 · dim_ubicacion. SERIAL genera la clave 1, 2, 3… La clave natural es
--          (estado, region_url) y no la región sola, porque hay nombres repetidos.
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

-- Paso 3 · dim_vehiculo. Clave natural: fabricante + línea de modelo + año.
-- Un vehículo genérico: fabricante + línea de modelo + año del modelo
CREATE TABLE gold.dim_vehiculo (
  vehiculo_key   SERIAL   PRIMARY KEY,
  fabricante     TEXT     NOT NULL,
  linea_modelo   TEXT     NOT NULL,
  anio_modelo    SMALLINT NOT NULL CHECK (anio_modelo BETWEEN 1900 AND 2022),
  CONSTRAINT uq_vehiculo UNIQUE (fabricante, linea_modelo, anio_modelo)
);

-- Paso 4 · dim_especificacion. Junta en una sola dimensión siete atributos chicos
--          que no merecen una tabla propia. UNIQUE NULLS NOT DISTINCT trata dos
--          cilindros NULL como iguales, para que la combinación no se repita.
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

-- Paso 5 · dim_condicion. Los CHECK listan los únicos valores que trae el dataset
--          más 'sin dato': si llega otro valor, la carga falla en lugar de aceptarlo.
-- Estado físico y legal del vehículo
CREATE TABLE gold.dim_condicion (
  condicion_key  SERIAL   PRIMARY KEY,
  condicion      TEXT     NOT NULL CHECK (condicion IN
                 ('new','like new','excellent','good','fair','salvage','sin dato')),
  estado_titulo  TEXT     NOT NULL CHECK (estado_titulo IN
                 ('clean','rebuilt','salvage','lien','missing','parts only','sin dato')),
  CONSTRAINT uq_condicion UNIQUE (condicion, estado_titulo)
);
