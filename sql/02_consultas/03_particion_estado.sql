-- =====================================================================
-- Proyecto final · Hito 2 · CSSJ Data Group
-- 03_particion_estado.sql: la fact particionada por estado (PARTITION BY LIST)
-- Es una copia de gold.fact_publicacion; la tabla original no se modifica.
-- PostgreSQL 18 · DBeaver (conexión autos_cssj)
--
-- Resumen del paso a paso:
--   1  Crear la tabla padre, que no guarda filas: solo define columnas y la regla
--      de partición LIST (estado).
--   2  Crear una partición (tabla hija) por estado.
--   3  Copiar la fact original; cada fila cae sola en la partición de su estado.
--   4 a 6  Evidencias: filas por partición, partition pruning y lectura completa.
-- =====================================================================

-- 1) Tabla padre: misma fact + la columna estado, que es la clave de partición.
--    En PostgreSQL la clave primaria de una tabla particionada debe incluir
--    la clave de partición, por eso es (estado, publicacion_id).
DROP TABLE IF EXISTS gold.fact_publicacion_estado;
CREATE TABLE gold.fact_publicacion_estado (
  estado             CHAR(2)       NOT NULL,
  publicacion_id     BIGINT        NOT NULL,
  fecha_key          INTEGER       NOT NULL REFERENCES gold.dim_fecha (fecha_key),
  ubicacion_key      INTEGER       NOT NULL REFERENCES gold.dim_ubicacion (ubicacion_key),
  vehiculo_key       INTEGER       NOT NULL REFERENCES gold.dim_vehiculo (vehiculo_key),
  especificacion_key INTEGER       NOT NULL REFERENCES gold.dim_especificacion (especificacion_key),
  condicion_key      INTEGER       NOT NULL REFERENCES gold.dim_condicion (condicion_key),
  precio             NUMERIC(10,2) NOT NULL CHECK (precio BETWEEN 500 AND 250000),
  odometro           INTEGER       CHECK (odometro BETWEEN 0 AND 1000000),
  antiguedad_anios   SMALLINT      NOT NULL,
  PRIMARY KEY (estado, publicacion_id)
) PARTITION BY LIST (estado);

-- 2) Una partición por estado (51: los 50 estados y D. C.)
--    El bloque DO recorre los estados de dim_ubicacion y crea, por ejemplo,
--    fact_publicacion_estado_tx FOR VALUES IN ('TX'). format() arma el nombre
--    de la tabla (%s) y el valor entre comillas (%L).
DO $$
DECLARE e TEXT;
BEGIN
  FOR e IN SELECT DISTINCT estado FROM gold.dim_ubicacion ORDER BY 1 LOOP
    EXECUTE format('CREATE TABLE gold.fact_publicacion_estado_%s PARTITION OF gold.fact_publicacion_estado FOR VALUES IN (%L)',
                   lower(e), e);
  END LOOP;
END $$;

-- 3) Carga desde la fact original
--    La fact no tiene el estado: se obtiene uniendo dim_ubicacion. Al insertar
--    en la tabla padre, PostgreSQL envía cada fila a la partición de su estado.
INSERT INTO gold.fact_publicacion_estado
SELECT u.estado, f.publicacion_id, f.fecha_key, f.ubicacion_key, f.vehiculo_key,
       f.especificacion_key, f.condicion_key, f.precio, f.odometro, f.antiguedad_anios
FROM gold.fact_publicacion f
JOIN gold.dim_ubicacion u ON u.ubicacion_key = f.ubicacion_key;
ANALYZE gold.fact_publicacion_estado;

-- 4) Evidencia: filas por partición (la más grande y la más chica)
--    pg_inherits lista las particiones de la tabla padre y tableoid indica en
--    qué partición está cada fila.
SELECT c.relname AS particion,
       pg_get_expr(c.relpartbound, c.oid) AS valores,
       (SELECT COUNT(*) FROM gold.fact_publicacion_estado p WHERE p.tableoid = c.oid) AS anuncios
FROM pg_inherits i
JOIN pg_class c ON c.oid = i.inhrelid
WHERE i.inhparent = 'gold.fact_publicacion_estado'::regclass
ORDER BY anuncios DESC;

-- 5) Evidencia: una consulta de un estado lee solo su partición (partition pruning)
--    En el plan aparece solo fact_publicacion_estado_tx.
EXPLAIN (ANALYZE)
SELECT COUNT(*), round(AVG(precio), 0) AS precio_prom
FROM gold.fact_publicacion_estado
WHERE estado = 'TX';

-- 5b) La misma consulta sobre la fact original: hay que unir dim_ubicacion y leer toda la fact
EXPLAIN (ANALYZE)
SELECT COUNT(*), round(AVG(f.precio), 0) AS precio_prom
FROM gold.fact_publicacion f
JOIN gold.dim_ubicacion u ON u.ubicacion_key = f.ubicacion_key
WHERE u.estado = 'TX';

-- 6) Comparación: sin filtro por estado, lee las 51 particiones
--    Sin filtro no hay nada que descartar: el plan junta las 51 (Append).
EXPLAIN
SELECT COUNT(*) FROM gold.fact_publicacion_estado;
