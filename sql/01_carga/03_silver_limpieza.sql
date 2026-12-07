-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa SILVER (limpieza y tipado)
-- Entrada : bronze.vehiculos_raw (426,880 filas, todo TEXT)
-- Salida  : silver.publicaciones (filas válidas, con tipos y valores normalizados)
--           silver.rechazos      (filas que no pasan las reglas, con el motivo)
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS silver;
DROP TABLE IF EXISTS silver.rechazos;
DROP TABLE IF EXISTS silver.publicaciones;

-- ---------------------------------------------------------------------
-- Problema de calidad 1: valores imposibles o de relleno.
-- Cada fila de bronze recibe como máximo un motivo de rechazo (el primero que aplique).
-- ---------------------------------------------------------------------
CREATE TABLE silver.rechazos (
  publicacion_id BIGINT PRIMARY KEY,
  motivo         TEXT NOT NULL,
  valor          TEXT
);

INSERT INTO silver.rechazos (publicacion_id, motivo, valor)
SELECT id::bigint, motivo, valor
FROM (
  SELECT id,
         CASE
           WHEN posting_date IS NULL AND year IS NULL AND manufacturer IS NULL AND model IS NULL
                THEN 'R1 fila vacía (sin fecha, año, marca ni modelo)'
           WHEN year IS NULL
                THEN 'R2 sin año del vehículo'
           WHEN price::numeric < 500
                THEN 'R3 precio menor a 500 USD (0, 1, "llamar", cuota)'
           WHEN price::numeric > 250000
                THEN 'R4 precio mayor a 250,000 USD (valor de relleno)'
           WHEN odometer::numeric > 1000000
                THEN 'R5 odómetro mayor a 1,000,000 millas'
         END AS motivo,
         CASE
           WHEN posting_date IS NULL AND year IS NULL THEN NULL
           WHEN year IS NULL THEN NULL
           WHEN price::numeric < 500 OR price::numeric > 250000 THEN price
           ELSE odometer
         END AS valor
  FROM bronze.vehiculos_raw
) r
WHERE motivo IS NOT NULL;

-- ---------------------------------------------------------------------
-- Tabla limpia: tipos correctos, categorías sin nulos ('sin dato') y
-- modelo normalizado (problema 3, menor). La regla es general y se aplica a
-- los modelos de todas las marcas (42 fabricantes y anuncios sin marca): minúsculas, sin guiones ni
-- símbolos, y la primera palabra como línea de modelo (dos si la primera es un
-- prefijo genérico). Ejemplos: 'f-150', 'f150 xlt' -> 'f150' (ford);
-- 'Silverado 1500', 'silverado 2500hd' -> 'silverado' (chevrolet);
-- 'Wrangler Unlimited' -> 'wrangler' (jeep); 'grand cherokee laredo' -> 'grand cherokee' (jeep);
-- 'civic ex', 'civic lx' -> 'civic' (honda).
-- Problema de calidad 2: el mismo vehículo (VIN) publicado varias veces.
-- No se borra ningún anuncio; se cuenta cuántas veces aparece el VIN y se
-- marca la publicación más reciente para no contar el mismo auto N veces.
-- ---------------------------------------------------------------------
CREATE TABLE silver.publicaciones AS
WITH base AS (
  SELECT b.id::bigint                                   AS publicacion_id,
         b.url,
         lower(trim(b.region))                          AS region,
         b.region_url,
         upper(trim(b.state))                           AS estado,
         b.price::numeric(10,2)                         AS precio,
         b.year::numeric::smallint                      AS anio_modelo,
         COALESCE(lower(trim(b.manufacturer)), 'sin dato') AS fabricante,
         lower(trim(b.model))                           AS modelo_anuncio,
         -- normalización: minúsculas, sin guiones ni símbolos, espacios simples
         NULLIF(trim(regexp_replace(regexp_replace(lower(COALESCE(b.model, '')), '[-_/.]', '', 'g'),
                                    '\s+', ' ', 'g')), '') AS modelo_norm,
         COALESCE(b.condition, 'sin dato')              AS condicion,
         CASE WHEN b.cylinders ~ '^\d+ cylinders$' THEN split_part(b.cylinders, ' ', 1)::smallint END AS cilindros,
         COALESCE(b.fuel, 'sin dato')                   AS combustible,
         b.odometer::numeric::int                       AS odometro,
         COALESCE(b.title_status, 'sin dato')           AS estado_titulo,
         COALESCE(b.transmission, 'sin dato')           AS transmision,
         NULLIF(upper(trim(b.vin)), '')                 AS vin_original,
         -- VIN estándar (desde 1981): 17 caracteres, sin I, O ni Q; los demás quedan en NULL
         CASE WHEN upper(trim(b.vin)) ~ '^[A-HJ-NPR-Z0-9]{17}$' THEN upper(trim(b.vin)) END AS vin,
         COALESCE(b.drive, 'sin dato')                  AS traccion,
         COALESCE(b.size, 'sin dato')                   AS tamano,
         COALESCE(lower(b.type), 'sin dato')            AS tipo,
         COALESCE(b.paint_color, 'sin dato')            AS color,
         -- coordenadas fuera de EE. UU. (174 filas) se dejan en NULL
         CASE WHEN b.lat::numeric BETWEEN 18 AND 72 AND b.long::numeric BETWEEN -180 AND -60
              THEN b.lat::numeric(9,6) END              AS latitud,
         CASE WHEN b.lat::numeric BETWEEN 18 AND 72 AND b.long::numeric BETWEEN -180 AND -60
              THEN b.long::numeric(9,6) END             AS longitud,
         b.posting_date::timestamptz                    AS fecha_publicacion
  FROM bronze.vehiculos_raw b
  WHERE NOT EXISTS (SELECT 1 FROM silver.rechazos r WHERE r.publicacion_id = b.id::bigint)
)
SELECT base.*,
       -- línea de modelo: primera palabra del modelo normalizado; dos palabras si la
       -- primera es un prefijo genérico (grand cherokee, santa fe, town country, ...)
       COALESCE(CASE WHEN split_part(modelo_norm, ' ', 1) IN
                          ('grand','santa','town','range','land','monte','el','new','model','super','e','c','s','m')
                          AND split_part(modelo_norm, ' ', 2) <> ''
                     THEN split_part(modelo_norm, ' ', 1) || ' ' || split_part(modelo_norm, ' ', 2)
                     ELSE split_part(modelo_norm, ' ', 1) END, 'sin dato') AS linea_modelo,
       CASE WHEN vin IS NULL THEN 1
            ELSE count(*) OVER (PARTITION BY vin) END::int AS publicaciones_vin,
       CASE WHEN vin IS NULL THEN true
            ELSE row_number() OVER (PARTITION BY vin ORDER BY fecha_publicacion DESC, publicacion_id DESC) = 1
       END AS es_ultima_publicacion_vin
FROM base;

ALTER TABLE silver.publicaciones ADD PRIMARY KEY (publicacion_id);
ANALYZE silver.publicaciones;

-- Resumen de la limpieza
SELECT motivo, COUNT(*) AS filas FROM silver.rechazos GROUP BY motivo ORDER BY motivo;
