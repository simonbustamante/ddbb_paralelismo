-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa GOLD · Tabla de hechos
-- fact_publicacion: hecho transaccional. Grano = 1 anuncio publicado en
-- Craigslist (el vendedor ofrece un vehículo a un precio, en una fecha y lugar).
-- =====================================================================
DROP TABLE IF EXISTS gold.fact_publicacion;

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

-- Índices sobre las claves foráneas (uniones con las dimensiones)
CREATE INDEX ix_fact_fecha          ON gold.fact_publicacion (fecha_key);
CREATE INDEX ix_fact_ubicacion      ON gold.fact_publicacion (ubicacion_key);
CREATE INDEX ix_fact_vehiculo       ON gold.fact_publicacion (vehiculo_key);
CREATE INDEX ix_fact_especificacion ON gold.fact_publicacion (especificacion_key);
CREATE INDEX ix_fact_condicion      ON gold.fact_publicacion (condicion_key);
