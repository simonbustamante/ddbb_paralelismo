-- =====================================================================
-- Proyecto final · Hito 2 · CSSJ Data Group
-- 01_consultas.sql: seis consultas analíticas sobre la capa gold de autos_cssj
-- PostgreSQL 18 · ejecutar en DBeaver (conexión autos_cssj), una a la vez con Ctrl+Enter
--
-- Cada consulta empieza con su pregunta y sus técnicas, y cada CTE lleva un
-- comentario "Paso N" que explica qué calcula:
--   C1 marcas más caras por tipo        C4 depreciación por marca
--   C2 condición y millaje              C5 tipos que concentran la oferta por región
--   C3 un mismo modelo entre estados    C6 dónde comprar o vender cada tipo
-- =====================================================================

-- ---------------------------------------------------------------------
-- C1 · ¿Qué marcas tienen el precio más alto dentro de cada tipo de vehículo?
-- Técnicas: CTE + percentile_cont (mediana) + RANK() OVER (PARTITION BY tipo)
-- ---------------------------------------------------------------------
-- Paso 1 · precio_marca: una fila por tipo y marca con su cantidad de anuncios y su
--          precio mediano. Se descartan tipos y marcas "sin dato" (y el tipo "other"),
--          y HAVING deja solo las combinaciones con al menos 300 anuncios.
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
-- Paso 2 · ranking: dentro de cada tipo (PARTITION BY tipo) numera las marcas de la
--          mediana más alta a la más baja. RANK() da el mismo puesto a los empates.
), ranking AS (
  SELECT *, RANK() OVER (PARTITION BY tipo ORDER BY precio_mediano DESC) AS puesto
  FROM precio_marca
)
-- Paso 3 · resultado: las tres marcas más caras de cada tipo.
SELECT tipo, puesto, fabricante, anuncios, round(precio_mediano::numeric, 0) AS precio_mediano
FROM ranking
WHERE puesto <= 3
ORDER BY tipo, puesto;

-- ---------------------------------------------------------------------
-- C2 · ¿Cuánto influyen la condición y el millaje en el precio?
-- Técnicas: CTE + ROLLUP (subtotal por condición y total general) + GROUPING()
-- ---------------------------------------------------------------------
-- Paso 1 · base: un anuncio por fila con su condición, su rango de millaje y su precio.
--          Solo anuncios con millaje y con una de las cuatro condiciones más comunes.
--          El número al inicio del rango ("1.", "2."…) sirve para ordenarlos.
WITH base AS (
  SELECT c.condicion,
         CASE WHEN f.odometro <  50000 THEN '1. 0-49k'
              WHEN f.odometro < 100000 THEN '2. 50-99k'
              WHEN f.odometro < 150000 THEN '3. 100-149k'
              ELSE                          '4. 150k o más' END AS millaje,
         f.precio
  FROM gold.fact_publicacion f
  JOIN gold.dim_condicion c ON c.condicion_key = f.condicion_key
  WHERE f.odometro IS NOT NULL
    AND c.condicion IN ('like new', 'excellent', 'good', 'fair')
)
-- Paso 2 · resultado: ROLLUP agrupa en tres niveles a la vez:
--          (condición, millaje) → subtotal por condición → total general.
--          GROUPING() vale 1 en las filas donde esa columna fue "sumada", y se usa
--          para rotularlas como 'subtotal' o 'TOTAL'.
SELECT CASE WHEN GROUPING(condicion) = 1 THEN 'TOTAL' ELSE condicion END            AS condicion,
       CASE WHEN GROUPING(millaje)   = 1 THEN 'subtotal' ELSE millaje END            AS millaje,
       COUNT(*)                                                                      AS anuncios,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY precio)::numeric, 0)        AS precio_mediano
FROM base
GROUP BY ROLLUP (condicion, millaje)
ORDER BY GROUPING(condicion), condicion, GROUPING(millaje), millaje;

-- ---------------------------------------------------------------------
-- C3 · ¿Cómo varía el precio de un mismo modelo entre estados?
-- Los 5 modelos más publicados, años 2015-2018: estado más barato y más caro
-- frente al promedio nacional del modelo.
-- Técnicas: CTE + AVG() OVER (PARTITION BY modelo) + RANK() en ambos sentidos
-- ---------------------------------------------------------------------
-- Paso 1 · modelos_top: los 5 modelos (marca + línea) con más anuncios.
WITH modelos_top AS (
  SELECT v.fabricante, v.linea_modelo
  FROM gold.fact_publicacion f
  JOIN gold.dim_vehiculo v ON v.vehiculo_key = f.vehiculo_key
  GROUP BY v.fabricante, v.linea_modelo
  ORDER BY COUNT(*) DESC
  LIMIT 5
-- Paso 2 · por_estado: precio promedio de cada uno de esos modelos en cada estado,
--          solo años 2015-2018 (autos de edad parecida) y estados con ≥ 20 anuncios.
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
-- Paso 3 · comparado: sin colapsar filas, agrega a cada estado el promedio nacional del
--          modelo (ponderado por anuncios: suma de precios / suma de anuncios) y dos
--          puestos: del más barato al más caro y al revés.
), comparado AS (
  SELECT *,
         SUM(precio_prom * anuncios) OVER w / SUM(anuncios) OVER w        AS prom_nacional,
         RANK() OVER (PARTITION BY modelo ORDER BY precio_prom ASC)       AS puesto_barato,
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
-- Paso 4 · resultado: el estado más barato y el más caro de cada modelo, con su
--          diferencia porcentual contra el promedio nacional.
FROM comparado
WHERE puesto_barato = 1 OR puesto_caro = 1
ORDER BY modelo, precio_prom;

-- ---------------------------------------------------------------------
-- C4 · ¿Qué marcas pierden valor más rápido por año y por cada 10,000 millas?
-- Pendientes de regresión lineal (regr_slope) por marca, con al menos 3,000 anuncios.
-- Técnicas: CTE + regr_slope + RANK() sobre la pérdida relativa
-- ---------------------------------------------------------------------
-- Paso 1 · base: anuncios con marca conocida, antigüedad de 1 a 20 años y millaje de
--          1,000 a 300,000 (se quitan los autos nuevos y los valores extremos).
WITH base AS (
  SELECT v.fabricante, f.precio, f.antiguedad_anios, f.odometro
  FROM gold.fact_publicacion f
  JOIN gold.dim_vehiculo v ON v.vehiculo_key = f.vehiculo_key
  WHERE v.fabricante <> 'sin dato'
    AND f.antiguedad_anios BETWEEN 1 AND 20
    AND f.odometro BETWEEN 1000 AND 300000
-- Paso 2 · pendientes: por marca, regr_slope(y, x) calcula la pendiente de la recta
--          precio = a + b·x. Con x = antigüedad, b es cuánto cambia el precio por año;
--          con x = millaje, por milla (× 10,000 = por cada 10,000 millas). La pendiente
--          es negativa, por eso se cambia de signo para leerla como pérdida.
--          Solo marcas con al menos 3,000 anuncios.
), pendientes AS (
  SELECT fabricante,
         COUNT(*)                                     AS anuncios,
         AVG(precio)                                  AS precio_prom,
         -regr_slope(precio, antiguedad_anios)        AS perdida_por_anio,
         -regr_slope(precio, odometro) * 10000        AS perdida_por_10k_millas
  FROM base
  GROUP BY fabricante
  HAVING COUNT(*) >= 3000
)
-- Paso 3 · resultado: ordena las marcas por pérdida anual como % de su precio promedio,
--          para comparar marcas caras y baratas en la misma escala.
SELECT RANK() OVER (ORDER BY perdida_por_anio / precio_prom DESC)   AS puesto,
       fabricante, anuncios,
       round(precio_prom, 0)                                        AS precio_prom,
       round(perdida_por_anio::numeric, 0)                          AS perdida_por_anio,
       round((100 * perdida_por_anio / precio_prom)::numeric, 1)    AS pct_por_anio,
       round(perdida_por_10k_millas::numeric, 0)                    AS perdida_por_10k_millas
FROM pendientes
ORDER BY puesto;

-- ---------------------------------------------------------------------
-- C5 · ¿Qué tipos de vehículo concentran la oferta en cada región?
-- Las 10 regiones de Craigslist con más anuncios y sus 3 tipos principales,
-- con su participación dentro de la región.
-- Técnicas: CTE + agregación en dos niveles + SUM() OVER + ROW_NUMBER() + DENSE_RANK()
-- ---------------------------------------------------------------------
-- Paso 1 · oferta: anuncios por región, estado y tipo (primer nivel de agregación).
--          La región va con su estado porque 21 nombres de región se repiten en más de un
--          estado (por ejemplo, columbus está en GA y en OH).
WITH oferta AS (
  SELECT u.region, u.estado, e.tipo, COUNT(*) AS anuncios
  FROM gold.fact_publicacion f
  JOIN gold.dim_ubicacion u      ON u.ubicacion_key = f.ubicacion_key
  JOIN gold.dim_especificacion e ON e.especificacion_key = f.especificacion_key
  WHERE e.tipo <> 'sin dato'
  GROUP BY u.region, u.estado, e.tipo
-- Paso 2 · con_totales: segundo nivel sin perder el detalle. SUM() OVER suma todos los
--          tipos de la región (total_region) y ROW_NUMBER() numera los tipos de la región
--          del más ofrecido al menos ofrecido.
), con_totales AS (
  SELECT *,
         SUM(anuncios) OVER (PARTITION BY region, estado)                       AS total_region,
         ROW_NUMBER() OVER (PARTITION BY region, estado ORDER BY anuncios DESC) AS puesto_tipo
  FROM oferta
-- Paso 3 · regiones_top: ordena las regiones por su total. DENSE_RANK() da el mismo
--          puesto a todas las filas (tipos) de una misma región, sin saltar números.
), regiones_top AS (
  SELECT *, DENSE_RANK() OVER (ORDER BY total_region DESC, region) AS puesto_region
  FROM con_totales
)
SELECT puesto_region, region, estado, total_region, puesto_tipo, tipo, anuncios,
       round(100.0 * anuncios / total_region, 1) AS pct_region
-- Paso 4 · resultado: las 10 regiones con más anuncios, sus 3 tipos principales y el
--          porcentaje de cada tipo dentro de la región.
FROM regiones_top
WHERE puesto_region <= 10 AND puesto_tipo <= 3
ORDER BY puesto_region, puesto_tipo;

-- ---------------------------------------------------------------------
-- C6 · ¿En qué estados conviene comprar o vender cada tipo de vehículo?
-- Años 2015-2018 (para comparar autos de edad parecida). Por tipo: estado con la
-- mediana más baja (comprar) y más alta (vender) frente a la mediana nacional del tipo.
-- Solo estados con al menos 50 anuncios del tipo y tipos con al menos 5 estados comparables.
-- Técnicas: CTE en cuatro niveles + percentile_cont (nacional y por estado) + RANK() en
-- ambos sentidos + COUNT() OVER
-- ---------------------------------------------------------------------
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
         RANK() OVER (PARTITION BY p.tipo ORDER BY p.mediana ASC)  AS puesto_barato,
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
