#!/bin/bash
# =====================================================================
# Proyecto final autos_cssj · CSSJ Data Group
# Exporta los resultados de C1 a C6 (sql/02_consultas/01_consultas.sql)
# a resultados/postgres/c1.csv ... c6.csv. Usar después de la carga.
# Uso (desde la raíz del repositorio):  ./scripts/exportar_resultados.sh
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/.."
SQL=sql/02_consultas/01_consultas.sql
OUT=resultados/postgres
mkdir -p "$OUT"

docker compose exec -T postgres pg_isready -U estudiante -d autos_cssj >/dev/null \
  || { echo "PostgreSQL no responde. Ejecutar primero ./scripts/cargar_postgres.sh"; exit 1; }

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
# Una consulta por bloque: cada una empieza en su línea "-- C<n> ·".
awk -v d="$TMP" '/^-- C[1-6] ·/ { f = d "/c" substr($2, 2, 1) ".sql" } f { print > f }' "$SQL"

for n in 1 2 3 4 5 6; do
  docker compose exec -T postgres psql -v ON_ERROR_STOP=1 -U estudiante -d autos_cssj --csv < "$TMP/c$n.sql" > "$OUT/c$n.csv"
  echo "c$n.csv  $(( $(wc -l < "$OUT/c$n.csv") - 1 )) filas"
done
