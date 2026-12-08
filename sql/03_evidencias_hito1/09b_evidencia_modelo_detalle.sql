-- Detalle: las 12 formas más frecuentes de escribir Silverado y Corvette (Chevrolet)
-- Paso 1 · Contar anuncios por línea de modelo y texto original.
-- Paso 2 · ROW_NUMBER() numera los textos de cada línea del más al menos frecuente.
-- Paso 3 · Quedarse con los 12 primeros de cada línea.
SELECT linea_modelo, modelo_anuncio, anuncios
FROM (
  SELECT linea_modelo, modelo_anuncio, COUNT(*) AS anuncios,
         ROW_NUMBER() OVER (PARTITION BY linea_modelo ORDER BY COUNT(*) DESC) AS pos
  FROM silver.publicaciones
  WHERE fabricante = 'chevrolet' AND linea_modelo IN ('silverado', 'corvette')
  GROUP BY linea_modelo, modelo_anuncio
) t
WHERE pos <= 12
ORDER BY linea_modelo DESC, anuncios DESC;
