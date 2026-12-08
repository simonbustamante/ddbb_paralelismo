-- =====================================================================
-- Proyecto final · Hito 2 · CSSJ Data Group
-- 02_optimizacion.sql: optimización de C3 y C1 (plan y tiempo antes y después)
-- PostgreSQL 18 · DBeaver (conexión autos_cssj) · una instrucción a la vez con Ctrl+Enter
-- Tiempos: Execution Time de EXPLAIN (ANALYZE, BUFFERS), mediana de 3 corridas
--
-- Estructura: para cada consulta, el problema que muestra el plan, la versión
-- ANTES, el cambio y la versión DESPUÉS. EXPLAIN (ANALYZE, BUFFERS) ejecuta la
-- consulta de verdad y muestra, por cada nodo del plan, las filas estimadas y
-- reales, el tiempo y los bloques leídos (Buffers).
--   C3: reescribir para agregar antes de unir dim_ubicacion.
--   C1: precalcular la mediana en una vista materializada.
-- Las líneas "-- → __NOMBRE__" marcan el final de cada versión (las usa el notebook).
-- =====================================================================

-- =====================================================================
-- C3 · Precio de un mismo modelo entre estados
-- Problema: el planificador estima 1 fila para los 5 modelos (LIMIT 5) y
-- elige un Nested Loop contra dim_ubicacion que recorre 18,968 filas por
-- cada una de las 426 ubicaciones (descarta 8,061,400 combinaciones).
-- Solución: agregar primero por ubicacion_key (20 vehículos × ubicaciones)
-- y unir dim_ubicacion después, sobre el resultado ya reducido.
-- =====================================================================

-- ANTES (C3 original de 01_consultas.sql)
EXPLAIN (ANALYZE, BUFFERS)
-- Paso 1 · modelos_top: los 5 modelos (marca + línea) con más anuncios.
WITH modelos_top AS (
  SELECT v.fabricante, v.linea_modelo
  FROM gold.fact_publicacion f
  JOIN gold.dim_vehiculo v ON v.vehiculo_key = f.vehiculo_key
  GROUP BY v.fabricante, v.linea_modelo
  ORDER BY COUNT(*) DESC
  LIMIT 5
-- Paso 2 · por_estado: precio promedio de cada modelo en cada estado (2015-2018, ≥ 20
--          anuncios). Aquí se une dim_ubicacion dentro de la agregación: es el paso lento.
), por_estado AS (
  SELECT v.fabricante || ' ' || v.linea_modelo AS modelo,
         u.estado,
         COUNT(*)      AS anuncios,
         AVG(f.precio) AS precio_prom
  FROM gold.fact_publicacion f
  JOIN gold.dim_vehiculo v  ON v.vehiculo_key = f.vehiculo_key
  JOIN modelos_top t        ON t.fabricante = v.fabricante AND t.linea_modelo = v.linea_modelo
  JOIN gold.dim_ubicacion u ON u.ubicacion_key = f.ubicacion_key
  WHERE v.anio_modelo BETWEEN 2015 AND 2018
  GROUP BY 1, 2
  HAVING COUNT(*) >= 20
-- Paso 3 · comparado: promedio nacional ponderado del modelo y puestos del estado
--          más barato y más caro (igual que en la consulta original).
), comparado AS (
  SELECT *,
         SUM(precio_prom * anuncios) OVER w / SUM(anuncios) OVER w        AS prom_nacional,
         RANK() OVER (PARTITION BY modelo ORDER BY precio_prom)           AS puesto_barato,
         RANK() OVER (PARTITION BY modelo ORDER BY precio_prom DESC)      AS puesto_caro
  FROM por_estado
  WINDOW w AS (PARTITION BY modelo)
)
SELECT modelo,
       CASE WHEN puesto_barato = 1 THEN 'más barato' ELSE 'más caro' END AS extremo,
       estado, anuncios,
       round(precio_prom, 0)                                          AS precio_prom,
       round(prom_nacional, 0)                                        AS prom_nacional,
       round(100 * (precio_prom / prom_nacional - 1), 1)              AS dif_pct
FROM comparado
WHERE puesto_barato = 1 OR puesto_caro = 1
ORDER BY modelo, precio_prom;
-- → __C3_ANTES__

-- DESPUÉS (C3 reescrita: mismo resultado, 10 filas idénticas)
EXPLAIN (ANALYZE, BUFFERS)
-- Paso 1 · modelos_top: los 5 modelos (marca + línea) con más anuncios.
WITH modelos_top AS (
  SELECT v.fabricante, v.linea_modelo
  FROM gold.fact_publicacion f
  JOIN gold.dim_vehiculo v ON v.vehiculo_key = f.vehiculo_key
  GROUP BY v.fabricante, v.linea_modelo
  ORDER BY COUNT(*) DESC
  LIMIT 5
-- Paso 2 · por_ubicacion: agrega en la fact por modelo y ubicacion_key, sin tocar
--          dim_ubicacion. Guarda la suma de precios para calcular después el promedio exacto.
), por_ubicacion AS (
  SELECT v.fabricante || ' ' || v.linea_modelo AS modelo,
         f.ubicacion_key,
         COUNT(*)      AS anuncios,
         SUM(f.precio) AS suma_precio
  FROM gold.fact_publicacion f
  JOIN gold.dim_vehiculo v  ON v.vehiculo_key = f.vehiculo_key
  JOIN modelos_top t        ON t.fabricante = v.fabricante AND t.linea_modelo = v.linea_modelo
  WHERE v.anio_modelo BETWEEN 2015 AND 2018
  GROUP BY 1, 2
-- Paso 3 · por_estado: une dim_ubicacion sobre el resultado ya reducido (pocas filas)
--          y pasa de ubicación a estado: promedio = suma de precios / suma de anuncios.
), por_estado AS (
  SELECT p.modelo, u.estado,
         SUM(p.anuncios)                      AS anuncios,
         SUM(p.suma_precio) / SUM(p.anuncios) AS precio_prom
  FROM por_ubicacion p
  JOIN gold.dim_ubicacion u ON u.ubicacion_key = p.ubicacion_key
  GROUP BY 1, 2
  HAVING SUM(p.anuncios) >= 20
-- Paso 4 · comparado: promedio nacional ponderado del modelo y puestos del estado
--          más barato y más caro (igual que en la consulta original).
), comparado AS (
  SELECT *,
         SUM(precio_prom * anuncios) OVER w / SUM(anuncios) OVER w        AS prom_nacional,
         RANK() OVER (PARTITION BY modelo ORDER BY precio_prom)           AS puesto_barato,
         RANK() OVER (PARTITION BY modelo ORDER BY precio_prom DESC)      AS puesto_caro
  FROM por_estado
  WINDOW w AS (PARTITION BY modelo)
)
SELECT modelo,
       CASE WHEN puesto_barato = 1 THEN 'más barato' ELSE 'más caro' END AS extremo,
       estado, anuncios,
       round(precio_prom, 0)                                          AS precio_prom,
       round(prom_nacional, 0)                                        AS prom_nacional,
       round(100 * (precio_prom / prom_nacional - 1), 1)              AS dif_pct
FROM comparado
WHERE puesto_barato = 1 OR puesto_caro = 1
ORDER BY modelo, precio_prom;
-- → __C3_DESPUES__

-- =====================================================================
-- C1 · Marcas con el precio más alto dentro de cada tipo
-- Problema: la mediana obliga a ordenar las 271,874 filas que pasan el filtro
-- (Sort external merge en disco) cada vez que se ejecuta la consulta.
-- Solución: los datos son una extracción que se carga por lotes, así que la
-- mediana por tipo y marca se calcula una vez en una vista materializada y se
-- refresca después de cada carga. La consulta solo lee la vista (352 filas).
-- =====================================================================

-- ANTES (C1 original de 01_consultas.sql)
EXPLAIN (ANALYZE, BUFFERS)
-- Paso 1 · precio_marca: mediana por tipo y marca. percentile_cont ordena los precios de
--          cada grupo; con 271,874 filas ese orden no cabe en work_mem y va a disco.
WITH precio_marca AS (
  SELECT e.tipo,
         v.fabricante,
         COUNT(*)                                              AS anuncios,
         percentile_cont(0.5) WITHIN GROUP (ORDER BY f.precio) AS precio_mediano
  FROM gold.fact_publicacion f
  JOIN gold.dim_especificacion e ON e.especificacion_key = f.especificacion_key
  JOIN gold.dim_vehiculo v       ON v.vehiculo_key = f.vehiculo_key
  WHERE e.tipo NOT IN ('sin dato', 'other') AND v.fabricante <> 'sin dato'
  GROUP BY e.tipo, v.fabricante
  HAVING COUNT(*) >= 300
-- Paso 2 · ranking: puesto de cada marca dentro de su tipo.
), ranking AS (
  SELECT *, RANK() OVER (PARTITION BY tipo ORDER BY precio_mediano DESC) AS puesto
  FROM precio_marca
)
SELECT tipo, puesto, fabricante, anuncios, round(precio_mediano::numeric, 0) AS precio_mediano
FROM ranking
WHERE puesto <= 3
ORDER BY tipo, puesto;
-- → __C1_ANTES__

-- Vista materializada (se crea una vez y se refresca después de cada carga)
DROP MATERIALIZED VIEW IF EXISTS gold.mv_precio_tipo_marca;
CREATE MATERIALIZED VIEW gold.mv_precio_tipo_marca AS
SELECT e.tipo,
       v.fabricante,
       COUNT(*)                                              AS anuncios,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY f.precio) AS precio_mediano
FROM gold.fact_publicacion f
JOIN gold.dim_especificacion e ON e.especificacion_key = f.especificacion_key
JOIN gold.dim_vehiculo v       ON v.vehiculo_key = f.vehiculo_key
WHERE e.tipo NOT IN ('sin dato', 'other') AND v.fabricante <> 'sin dato'
GROUP BY e.tipo, v.fabricante;
CREATE UNIQUE INDEX ux_mv_precio_tipo_marca ON gold.mv_precio_tipo_marca (tipo, fabricante);
-- Después de cada carga: REFRESH MATERIALIZED VIEW CONCURRENTLY gold.mv_precio_tipo_marca;

-- Verificación de la vista y su índice (352 filas; 121 con al menos 300 anuncios)
SELECT m.schemaname, m.matviewname, i.indexname, i.indexdef,
       (SELECT COUNT(*) FROM gold.mv_precio_tipo_marca) AS filas,
       (SELECT COUNT(*) FROM gold.mv_precio_tipo_marca WHERE anuncios >= 300) AS filas_300
FROM pg_matviews m
JOIN pg_indexes i ON i.schemaname = m.schemaname AND i.tablename = m.matviewname
WHERE m.matviewname = 'mv_precio_tipo_marca';

-- DESPUÉS (C1 sobre la vista: mismo resultado, 31 filas idénticas)
EXPLAIN (ANALYZE, BUFFERS)
-- Paso único · ranking: la mediana ya está calculada en la vista (352 filas); solo se
--          filtran las combinaciones con ≥ 300 anuncios y se numeran las marcas por tipo.
WITH ranking AS (
  SELECT *, RANK() OVER (PARTITION BY tipo ORDER BY precio_mediano DESC) AS puesto
  FROM gold.mv_precio_tipo_marca
  WHERE anuncios >= 300
)
SELECT tipo, puesto, fabricante, anuncios, round(precio_mediano::numeric, 0) AS precio_mediano
FROM ranking
WHERE puesto <= 3
ORDER BY tipo, puesto;
-- → __C1_DESPUES__
