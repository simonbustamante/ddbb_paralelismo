-- Resumen del problema 2 en la fact
SELECT COUNT(*)                                            AS publicaciones,
       COUNT(*) FILTER (WHERE vin IS NOT NULL)             AS con_vin_valido,
       COUNT(DISTINCT vin)                                 AS vehiculos_distintos,
       COUNT(*) FILTER (WHERE NOT es_ultima_publicacion_vin) AS republicaciones,
       COUNT(*) FILTER (WHERE es_ultima_publicacion_vin)   AS publicaciones_unicas
FROM gold.fact_publicacion;
