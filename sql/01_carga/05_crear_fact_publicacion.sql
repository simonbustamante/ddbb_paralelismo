-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa GOLD · Tabla de hechos
-- fact_publicacion: hecho transaccional. Grano = 1 anuncio publicado en
-- Craigslist (el vendedor ofrece un vehículo a un precio, en una fecha y lugar).
--
-- Resumen del paso a paso:
--   Paso 1  Borrar la fact de una corrida anterior.
--   Paso 2  Crear la fact: clave primaria, 5 claves foráneas, medidas con CHECK
--           y atributos propios del anuncio.
--   Paso 3  Crear un índice por cada clave foránea.
-- =====================================================================
-- Paso 1 · Volver a crear la fact desde cero.
DROP TABLE IF EXISTS gold.fact_publicacion;

-- Paso 2 · La fact. publicacion_id (el id del anuncio) es la clave primaria.
--          REFERENCES crea una clave foránea: cada fila debe apuntar a una fila que
--          exista en la dimensión. Los CHECK de precio y odómetro repiten las reglas
--          R3, R4 y R5 de silver como última barrera: si alguien carga sin pasar por
--          silver, PostgreSQL rechaza la fila.
CREATE TABLE gold.fact_publicacion (
  publicacion_id      BIGINT       PRIMARY KEY,            -- id del anuncio en Craigslist
  fecha_key           INTEGER      NOT NULL REFERENCES gold.dim_fecha (fecha_key),
  ubicacion_key       INTEGER      NOT NULL REFERENCES gold.dim_ubicacion (ubicacion_key),
  vehiculo_key        INTEGER      NOT NULL REFERENCES gold.dim_vehiculo (vehiculo_key),
  especificacion_key  INTEGER      NOT NULL REFERENCES gold.dim_especificacion (especificacion_key),
  condicion_key       INTEGER      NOT NULL REFERENCES gold.dim_condicion (condicion_key),
  -- medidas
  precio              NUMERIC(10,2) NOT NULL CHECK (precio BETWEEN 500 AND 250000),
  odometro            INTEGER       CHECK (odometro BETWEEN 0 AND 1000000),   -- NULL = no informado
  antiguedad_anios    SMALLINT      NOT NULL CHECK (antiguedad_anios BETWEEN 0 AND 125),
  -- atributos propios del anuncio (dimensiones degeneradas)
  vin                 VARCHAR(17),
  publicaciones_vin   INTEGER       NOT NULL CHECK (publicaciones_vin >= 1),
  es_ultima_publicacion_vin BOOLEAN NOT NULL,
  latitud             NUMERIC(9,6)  CHECK (latitud BETWEEN 18 AND 72),
  longitud            NUMERIC(9,6)  CHECK (longitud BETWEEN -180 AND -60),
  url                 TEXT          NOT NULL
);

-- Paso 3 · PostgreSQL no crea índices para las claves foráneas (solo para la PK y
--          los UNIQUE). Se crean aquí para que las uniones fact-dimensión y los
--          filtros por clave no recorran toda la fact.
-- Índices sobre las claves foráneas (uniones con las dimensiones)
CREATE INDEX ix_fact_fecha          ON gold.fact_publicacion (fecha_key);
CREATE INDEX ix_fact_ubicacion      ON gold.fact_publicacion (ubicacion_key);
CREATE INDEX ix_fact_vehiculo       ON gold.fact_publicacion (vehiculo_key);
CREATE INDEX ix_fact_especificacion ON gold.fact_publicacion (especificacion_key);
CREATE INDEX ix_fact_condicion      ON gold.fact_publicacion (condicion_key);
