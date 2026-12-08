-- =====================================================================
-- Hito 1 · CSSJ Data Group · Capa SILVER (limpieza y tipado)
-- Entrada : bronze.vehiculos_raw (426,880 filas, todo TEXT)
-- Salida  : silver.publicaciones (filas válidas, con tipos y valores normalizados)
--           silver.rechazos      (filas que no pasan las reglas, con el motivo)
--
-- Resumen del paso a paso:
--   Paso 0  Preparar el esquema y borrar las tablas de una corrida anterior.
--   Paso 1  Crear silver.rechazos.
--   Paso 2  Llenar silver.rechazos: a cada fila de bronze se le asigna el primer
--           motivo de rechazo que cumpla (reglas R1 a R5). Resultado: 43,783 filas.
--   Paso 3  Crear silver.publicaciones con las filas que NO están en rechazos:
--           3a convertir tipos, normalizar textos y validar VIN y coordenadas;
--           3b calcular la línea de modelo y marcar los VIN repetidos con
--              funciones de ventana. Resultado: 383,097 filas.
--   Paso 4  Clave primaria, estadísticas y resumen por motivo.
-- =====================================================================

-- Paso 0 · Esquema silver. Los DROP permiten volver a ejecutar el script desde cero.
CREATE SCHEMA IF NOT EXISTS silver;
DROP TABLE IF EXISTS silver.rechazos;
DROP TABLE IF EXISTS silver.publicaciones;

-- ---------------------------------------------------------------------
-- Problema de calidad 1: valores imposibles o de relleno.
-- Cada fila de bronze recibe como máximo un motivo de rechazo (el primero que aplique).
-- ---------------------------------------------------------------------
-- Paso 1 · Tabla de cuarentena: el id del anuncio, el motivo y el valor que lo invalidó.
--          No se borra nada: cada fila descartada queda aquí para poder revisarla.
CREATE TABLE silver.rechazos (
  publicacion_id BIGINT PRIMARY KEY,
  motivo         TEXT NOT NULL,
  valor          TEXT
);

-- Paso 2 · Clasificar cada fila de bronze. La subconsulta evalúa las reglas en orden
--          con un CASE: la primera que se cumple da el motivo y las demás ya no se
--          evalúan, así que cada fila tiene un solo motivo. Si ninguna se cumple, el
--          motivo queda en NULL y el WHERE final deja la fila fuera de rechazos.
--          R1 fila vacía (68) · R2 sin año (1,137) · R3 precio < 500 (42,062)
--          R4 precio > 250,000 (95) · R5 odómetro > 1,000,000 (421)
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
         -- valor: el dato que causó el rechazo (precio u odómetro); NULL en R1 y R2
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
-- Paso 3 · Crear silver.publicaciones con CREATE TABLE ... AS: la tabla toma las
--          columnas y los tipos del SELECT.
CREATE TABLE silver.publicaciones AS
-- Paso 3a · base: una fila por anuncio válido, con cada columna convertida de TEXT
--           a su tipo y con los textos normalizados (minúsculas, sin espacios extra).
--           COALESCE(..., 'sin dato') reemplaza los nulos de las categorías, para que
--           ninguna dimensión de gold tenga claves nulas.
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
         -- cilindros: '6 cylinders' -> 6; 'other' u otro texto -> NULL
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
         -- fecha ISO con zona horaria ('2021-04-05T11:20:11-0400') -> TIMESTAMPTZ
         b.posting_date::timestamptz                    AS fecha_publicacion
  FROM bronze.vehiculos_raw b
  -- solo las filas que no quedaron en rechazos en el paso 2
  WHERE NOT EXISTS (SELECT 1 FROM silver.rechazos r WHERE r.publicacion_id = b.id::bigint)
)
-- Paso 3b · Sobre base se agregan tres columnas calculadas:
--           linea_modelo, publicaciones_vin y es_ultima_publicacion_vin.
SELECT base.*,
       -- línea de modelo: primera palabra del modelo normalizado; dos palabras si la
       -- primera es un prefijo genérico (grand cherokee, santa fe, town country, ...)
       COALESCE(CASE WHEN split_part(modelo_norm, ' ', 1) IN
                          ('grand','santa','town','range','land','monte','el','new','model','super','e','c','s','m')
                          AND split_part(modelo_norm, ' ', 2) <> ''
                     THEN split_part(modelo_norm, ' ', 1) || ' ' || split_part(modelo_norm, ' ', 2)
                     ELSE split_part(modelo_norm, ' ', 1) END, 'sin dato') AS linea_modelo,
       -- ventana COUNT(*) OVER (PARTITION BY vin): cuántos anuncios tiene el mismo VIN,
       -- sin agrupar filas (cada anuncio conserva su fila). Sin VIN válido cuenta 1.
       CASE WHEN vin IS NULL THEN 1
            ELSE count(*) OVER (PARTITION BY vin) END::int AS publicaciones_vin,
       -- ventana ROW_NUMBER(): numera los anuncios de cada VIN del más reciente al más
       -- antiguo; el número 1 es la última publicación de ese auto.
       CASE WHEN vin IS NULL THEN true
            ELSE row_number() OVER (PARTITION BY vin ORDER BY fecha_publicacion DESC, publicacion_id DESC) = 1
       END AS es_ultima_publicacion_vin
FROM base;

-- Paso 4 · Clave primaria (garantiza un anuncio por fila) y estadísticas para el
--          planificador. Después, el resumen de cuántas filas descartó cada regla.
ALTER TABLE silver.publicaciones ADD PRIMARY KEY (publicacion_id);
ANALYZE silver.publicaciones;

-- Resumen de la limpieza
SELECT motivo, COUNT(*) AS filas FROM silver.rechazos GROUP BY motivo ORDER BY motivo;
