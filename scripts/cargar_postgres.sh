#!/bin/bash
# =====================================================================
# Proyecto final autos_cssj · CSSJ Data Group
# Carga completa en PostgreSQL: bronze -> silver -> gold, más la vista
# materializada y la copia particionada del Hito 2.
# Uso (desde la raíz del repositorio):  ./scripts/cargar_postgres.sh
#   PG_PORT=5440 ./scripts/cargar_postgres.sh   para usar otro puerto (por defecto 5433)
# Requiere: Docker con Compose y data/vehicles.csv (ver data/README.md).
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/.."
CSV=data/vehicles.csv
[ -f "$CSV" ] || { echo "Falta $CSV (ver data/README.md)"; exit 1; }

psql_() { docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U estudiante -d autos_cssj "$@"; }
paso()  { echo; echo "== $1"; }

paso "1. Encender PostgreSQL 18"
docker compose up -d postgres
until docker compose exec -T postgres pg_isready -U estudiante -d autos_cssj >/dev/null 2>&1; do sleep 1; done

# Protección: los scripts hacen DROP y vuelven a crear las tablas.
if [ "$(psql_ -At -c "SELECT to_regclass('bronze.vehiculos_raw') IS NOT NULL")" = "t" ] && [ "${FORZAR:-0}" != "1" ]; then
  echo "La base ya tiene datos. Para recrearla desde cero: FORZAR=1 ./scripts/cargar_postgres.sh"; exit 1
fi
[ "${FORZAR:-0}" = "1" ] && psql_ -q -c "DROP TABLE IF EXISTS gold.fact_publicacion_estado CASCADE; DROP MATERIALIZED VIEW IF EXISTS gold.mv_precio_tipo_marca;"

paso "2. Bronze: tabla cruda y COPY del CSV completo"
psql_ -q < sql/01_carga/01_crear_bronze.sql
time (psql_ -c "\copy bronze.vehiculos_raw FROM STDIN WITH (FORMAT csv, HEADER true)" < "$CSV")

paso "3. Silver: limpieza (reglas R1 a R5), tipado, VIN y línea de modelo"
time psql_ < sql/01_carga/03_silver_limpieza.sql

paso "4. Gold: modelo estrella (5 dimensiones y la fact)"
psql_ -q < sql/01_carga/04_crear_dimensiones.sql
psql_ -q < sql/01_carga/05_crear_fact_publicacion.sql
time psql_ < sql/01_carga/06_cargar_gold.sql

paso "5. Hito 2: vista materializada de C1 y fact particionada por estado"
sed -n '/^DROP MATERIALIZED VIEW/,/^CREATE UNIQUE INDEX.*;/p' sql/02_consultas/02_optimizacion.sql | psql_ -q
sed -n '/^DROP TABLE IF EXISTS gold.fact_publicacion_estado/,/^ANALYZE gold.fact_publicacion_estado;/p' sql/02_consultas/03_particion_estado.sql | psql_ -q

paso "6. Verificación de conteos"
psql_ < sql/03_evidencias_hito1/07_conteos.sql
psql_ -c "SELECT (SELECT count(*) FROM gold.mv_precio_tipo_marca) AS filas_vista, (SELECT count(*) FROM gold.fact_publicacion_estado) AS filas_particionada;"
echo; echo "Listo. Esperado: bronze 426,880 · silver 383,097 · rechazos 43,783 · fact 383,097 · vista 352 · particionada 383,097"
