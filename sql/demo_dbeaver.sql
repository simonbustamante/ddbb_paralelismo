-- =====================================================================
-- Demo en DBeaver · proyecto final autos_cssj · CSSJ Data Group
-- Conexión: localhost:5432, base autos_cssj, usuario estudiante.
-- Ejecutar cada bloque con Ctrl+Enter (cursor dentro del bloque), en este orden.
-- Las sentencias son copias exactas de los scripts de sql/ (este archivo lo genera
-- _herramientas_claude; si cambian los scripts, volver a generarlo).
-- =====================================================================

-- 1 · Celina · La carga: filas de cada capa (bronze -> silver -> gold)
-- Evidencia de carga: SELECT COUNT(*) por tabla en las tres capas
-- Paso único · Un COUNT(*) por tabla, unidos con UNION ALL en una sola tabla de
--   resultados. La columna orden mantiene el orden bronze -> silver -> gold.
--   Esperado: 426,880 · 383,097 · 43,783 · 32 · 426 · 19,610 · 15,694 · 45 · 383,097
SELECT capa, tabla, filas FROM (
  SELECT 1 AS orden, 'bronze' AS capa, 'vehiculos_raw' AS tabla, COUNT(*) AS filas FROM bronze.vehiculos_raw
  UNION ALL SELECT 2, 'silver', 'publicaciones',      COUNT(*) FROM silver.publicaciones
  UNION ALL SELECT 3, 'silver', 'rechazos',           COUNT(*) FROM silver.rechazos
  UNION ALL SELECT 4, 'gold',   'dim_fecha',          COUNT(*) FROM gold.dim_fecha
  UNION ALL SELECT 5, 'gold',   'dim_ubicacion',      COUNT(*) FROM gold.dim_ubicacion
  UNION ALL SELECT 6, 'gold',   'dim_vehiculo',       COUNT(*) FROM gold.dim_vehiculo
  UNION ALL SELECT 7, 'gold',   'dim_especificacion', COUNT(*) FROM gold.dim_especificacion
  UNION ALL SELECT 8, 'gold',   'dim_condicion',      COUNT(*) FROM gold.dim_condicion
  UNION ALL SELECT 9, 'gold',   'fact_publicacion',   COUNT(*) FROM gold.fact_publicacion
) t ORDER BY orden;

-- 2 · Celina · Rechazos por regla de calidad
-- Paso único · Agrupa silver.rechazos por motivo: cuántas filas descartó cada regla.
SELECT motivo, COUNT(*) AS filas FROM silver.rechazos GROUP BY motivo ORDER BY motivo;

-- 3 · José · C6: en qué estados conviene comprar o vender cada tipo
-- Paso 1 · base: un anuncio por fila con su tipo, estado y precio; años 2015-2018 y
--          tipos conocidos (sin "sin dato" ni "other").
WITH base AS (
  SELECT e.tipo, u.estado, f.precio
  FROM gold.fact_publicacion f
  JOIN gold.dim_especificacion e ON e.especificacion_key = f.especificacion_key
  JOIN gold.dim_vehiculo v       ON v.vehiculo_key = f.vehiculo_key
  JOIN gold.dim_ubicacion u      ON u.ubicacion_key = f.ubicacion_key
  WHERE e.tipo NOT IN ('sin dato', 'other')
    AND v.anio_modelo BETWEEN 2015 AND 2018
-- Paso 2 · nacional: mediana de precio de cada tipo en todo EE. UU. (la referencia).
), nacional AS (
  SELECT tipo, COUNT(*) AS anuncios_nac,
         percentile_cont(0.5) WITHIN GROUP (ORDER BY precio) AS mediana_nac
  FROM base
  GROUP BY tipo
-- Paso 3 · por_estado: mediana de cada tipo en cada estado, solo con ≥ 50 anuncios
--          para que la mediana no dependa de unos pocos autos.
), por_estado AS (
  SELECT tipo, estado, COUNT(*) AS anuncios,
         percentile_cont(0.5) WITHIN GROUP (ORDER BY precio) AS mediana
  FROM base
  GROUP BY tipo, estado
  HAVING COUNT(*) >= 50
-- Paso 4 · ranking: une cada estado con la mediana nacional de su tipo, numera los estados
--          del más barato al más caro y al revés, y cuenta cuántos estados entran por tipo.
), ranking AS (
  SELECT p.*, n.mediana_nac,
         RANK() OVER (PARTITION BY p.tipo ORDER BY p.mediana)      AS puesto_barato,
         RANK() OVER (PARTITION BY p.tipo ORDER BY p.mediana DESC) AS puesto_caro,
         COUNT(*) OVER (PARTITION BY p.tipo)                        AS estados_comparados
  FROM por_estado p
  JOIN nacional n ON n.tipo = p.tipo
)
SELECT tipo,
       CASE WHEN puesto_barato = 1 THEN 'comprar' ELSE 'vender' END AS conviene,
       estado, anuncios, estados_comparados,
       round(mediana::numeric, 0)                                AS precio_mediano,
       round(mediana_nac::numeric, 0)                            AS mediana_nacional,
       round((100 * (mediana / mediana_nac - 1))::numeric, 1)    AS dif_pct
-- Paso 5 · resultado: por tipo, el estado más barato (conviene comprar) y el más caro
--          (conviene vender), solo en tipos con al menos 5 estados comparables.
FROM ranking
WHERE (puesto_barato = 1 OR puesto_caro = 1)
  AND estados_comparados >= 5
ORDER BY tipo, mediana;

-- 4 · José · C1 ANTES: buscar "Sort Method: external merge  Disk" y "Execution Time"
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

-- 5 · José · C1 DESPUÉS, sobre la vista materializada: buscar "Seq Scan on mv_precio_tipo_marca"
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

-- 6 · José · Partición: Texas en la tabla particionada (solo fact_publicacion_estado_tx, Buffers 217)
--    En el plan aparece solo fact_publicacion_estado_tx.
EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*), round(AVG(precio), 0) AS precio_prom
FROM gold.fact_publicacion_estado
WHERE estado = 'TX';

-- 7 · José · La misma consulta sobre la fact original (lee toda la fact)
EXPLAIN (ANALYZE, BUFFERS)
SELECT COUNT(*), round(AVG(f.precio), 0) AS precio_prom
FROM gold.fact_publicacion f
JOIN gold.dim_ubicacion u ON u.ubicacion_key = f.ubicacion_key
WHERE u.estado = 'TX';
