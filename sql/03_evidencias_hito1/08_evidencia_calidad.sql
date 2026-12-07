-- Problema 2: el mismo vehículo (VIN) publicado varias veces
SELECT f.vin, v.fabricante, v.linea_modelo, v.anio_modelo,
       f.publicaciones_vin,
       COUNT(DISTINCT u.estado)        AS estados,
       COUNT(DISTINCT u.region_url)    AS regiones,
       MIN(f.precio) AS precio_min, MAX(f.precio) AS precio_max,
       COUNT(*) FILTER (WHERE f.es_ultima_publicacion_vin) AS marcadas_ultima
FROM gold.fact_publicacion f
JOIN gold.dim_vehiculo v  ON v.vehiculo_key = f.vehiculo_key
JOIN gold.dim_ubicacion u ON u.ubicacion_key = f.ubicacion_key
WHERE f.vin IS NOT NULL
GROUP BY f.vin, v.fabricante, v.linea_modelo, v.anio_modelo, f.publicaciones_vin
ORDER BY f.publicaciones_vin DESC
LIMIT 10;
