-- Normalización del modelo: textos originales agrupados en una línea de modelo
WITH textos AS (
  SELECT fabricante, linea_modelo, modelo_anuncio, COUNT(*) AS n
  FROM silver.publicaciones
  WHERE (fabricante = 'ford'      AND linea_modelo = 'f150')
     OR (fabricante = 'chevrolet' AND linea_modelo IN ('silverado', 'corvette'))
  GROUP BY fabricante, linea_modelo, modelo_anuncio
)
SELECT fabricante, linea_modelo,
       COUNT(*) AS textos_distintos,
       SUM(n)   AS anuncios,
       array_to_string((array_agg(modelo_anuncio || ' (' || n || ')' ORDER BY n DESC))[1:4], ' | ') AS textos_mas_frecuentes
FROM textos
GROUP BY fabricante, linea_modelo
ORDER BY anuncios DESC;
