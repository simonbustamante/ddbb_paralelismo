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
