-- =====================================================================
-- Hito 1 · CSSJ Data Group · Carga GOLD desde silver (INSERT ... SELECT)
-- =====================================================================
INSERT INTO gold.dim_fecha
SELECT to_char(d, 'YYYYMMDD')::int, d, extract(year FROM d), extract(month FROM d),
       (ARRAY['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'])[extract(month FROM d)],
       extract(day FROM d), extract(isodow FROM d),
       (ARRAY['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])[extract(isodow FROM d)],
       extract(week FROM d), extract(isodow FROM d) IN (6, 7)
FROM (SELECT DISTINCT (fecha_publicacion AT TIME ZONE 'UTC')::date AS d FROM silver.publicaciones) f;

INSERT INTO gold.dim_ubicacion (estado, nombre_estado, region, region_url)
SELECT DISTINCT ON (p.estado, p.region_url) p.estado, e.nombre, p.region, p.region_url
FROM silver.publicaciones p
JOIN (VALUES ('AL','Alabama'),('AK','Alaska'),('AZ','Arizona'),('AR','Arkansas'),('CA','California'),
  ('CO','Colorado'),('CT','Connecticut'),('DE','Delaware'),('DC','District of Columbia'),('FL','Florida'),
  ('GA','Georgia'),('HI','Hawaii'),('ID','Idaho'),('IL','Illinois'),('IN','Indiana'),('IA','Iowa'),
  ('KS','Kansas'),('KY','Kentucky'),('LA','Louisiana'),('ME','Maine'),('MD','Maryland'),('MA','Massachusetts'),
  ('MI','Michigan'),('MN','Minnesota'),('MS','Mississippi'),('MO','Missouri'),('MT','Montana'),('NE','Nebraska'),
  ('NV','Nevada'),('NH','New Hampshire'),('NJ','New Jersey'),('NM','New Mexico'),('NY','New York'),
  ('NC','North Carolina'),('ND','North Dakota'),('OH','Ohio'),('OK','Oklahoma'),('OR','Oregon'),
  ('PA','Pennsylvania'),('RI','Rhode Island'),('SC','South Carolina'),('SD','South Dakota'),('TN','Tennessee'),
  ('TX','Texas'),('UT','Utah'),('VT','Vermont'),('VA','Virginia'),('WA','Washington'),('WV','West Virginia'),
  ('WI','Wisconsin'),('WY','Wyoming')) AS e(codigo, nombre) ON e.codigo = p.estado
ORDER BY p.estado, p.region_url, p.region;

INSERT INTO gold.dim_vehiculo (fabricante, linea_modelo, anio_modelo)
SELECT DISTINCT fabricante, linea_modelo, anio_modelo FROM silver.publicaciones;

INSERT INTO gold.dim_especificacion (tipo, combustible, transmision, traccion, tamano, cilindros, color)
SELECT DISTINCT tipo, combustible, transmision, traccion, tamano, cilindros, color FROM silver.publicaciones;

INSERT INTO gold.dim_condicion (condicion, estado_titulo)
SELECT DISTINCT condicion, estado_titulo FROM silver.publicaciones;

INSERT INTO gold.fact_publicacion
SELECT p.publicacion_id,
       to_char((p.fecha_publicacion AT TIME ZONE 'UTC')::date, 'YYYYMMDD')::int,
       u.ubicacion_key, v.vehiculo_key, s.especificacion_key, c.condicion_key,
       p.precio, p.odometro,
       GREATEST(2021 - p.anio_modelo, 0),
       p.vin, p.publicaciones_vin, p.es_ultima_publicacion_vin,
       p.latitud, p.longitud, p.url
FROM silver.publicaciones p
JOIN gold.dim_ubicacion u ON u.estado = p.estado AND u.region_url = p.region_url
JOIN gold.dim_vehiculo v  ON v.fabricante = p.fabricante AND v.linea_modelo = p.linea_modelo
                         AND v.anio_modelo = p.anio_modelo
JOIN gold.dim_especificacion s ON (s.tipo, s.combustible, s.transmision, s.traccion, s.tamano, s.color)
                                = (p.tipo, p.combustible, p.transmision, p.traccion, p.tamano, p.color)
                              AND s.cilindros IS NOT DISTINCT FROM p.cilindros
JOIN gold.dim_condicion c ON c.condicion = p.condicion AND c.estado_titulo = p.estado_titulo;

ANALYZE gold.fact_publicacion;
