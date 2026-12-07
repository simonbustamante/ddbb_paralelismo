# autos_cssj · Precio de autos usados en EE. UU.

Proyecto final de **Sistemas de Gestión de Base de Datos y Paralelismo de Datos** (UIP, Maestría en Ciencia de Datos, 008-30104, IV trimestre 2026), hecho por **CSSJ Data Group**:

| Integrante | Rol |
|---|---|
| Simón Bustamante | Coordinación y arquitectura |
| Celina Charama | Ingeniería de datos y documentación |
| José Neira | Modelado y consultas SQL |
| Edgar Simmons | Procesamiento paralelo y validación |

**Pregunta:** ¿Qué factores determinan el precio de un auto usado en EE. UU. y en qué estados conviene comprar o vender cada tipo de vehículo?

**Datos:** Craigslist Cars & Trucks (Kaggle, Austin Reese): `vehicles.csv`, 1.45 GB, 426,880 anuncios y 26 columnas, de una sola extracción hecha entre el 4 de abril y el 5 de mayo de 2021. Cada fila es un anuncio publicado (oferta); el dataset no registra ventas.

## Estructura

```
docker-compose.yml          PostgreSQL 18
requirements.txt            entorno de Python (PySpark, DuckDB, pandas, matplotlib, Jupyter)
data/                       aquí va vehicles.csv (no se sube; ver data/README.md)
scripts/cargar_postgres.sh  carga completa bronze -> silver -> gold en un paso
sql/01_carga/               Módulos 1 y 2: creación y carga del modelo
  01_crear_bronze.sql         copia cruda del CSV, todo TEXT
  03_silver_limpieza.sql      reglas R1 a R5, tipado, VIN, línea de modelo, ventanas por VIN
  04_crear_dimensiones.sql    5 dimensiones del modelo estrella
  05_crear_fact_publicacion.sql  fact (grano: un anuncio)
  06_cargar_gold.sql          INSERT ... SELECT desde silver
sql/02_consultas/           Módulos 2 y 3
  01_consultas.sql            C1 a C6: consultas analíticas (CTE, ventanas, ROLLUP, regr_slope)
  02_optimizacion.sql         C3 y C1: planes y tiempos antes y después (EXPLAIN ANALYZE)
  03_particion_estado.sql     copia de la fact particionada por estado (PARTITION BY LIST)
sql/03_evidencias_hito1/    conteos y evidencias de calidad del Hito 1
notebooks/
  01_spark_duckdb.ipynb       Módulo 4: PySpark sobre el CSV completo, plan de C6 y comparación con DuckDB
  02_hallazgos_graficos.ipynb gráficos de los hallazgos
resultados/postgres/        resultados de C1 a C6 en PostgreSQL (referencia)
resultados/spark/           resultados de Spark (iguales a PostgreSQL) y tiempos Spark vs DuckDB
graficos/                   6 gráficos PNG
docs/                       informe (PDF) y presentación
```

## Cómo reproducir

Requisitos: Docker con Compose, Python 3.12, Java 17 (`sudo apt install openjdk-17-jre-headless`), unos 4 GB libres en disco y 8 GB de RAM.

### 1. Datos

Descargar el dataset y dejarlo en `data/vehicles.csv` (instrucciones en [data/README.md](data/README.md)).

### 2. PostgreSQL: modelo y carga

```bash
./scripts/cargar_postgres.sh               # o PG_PORT=5433 ./scripts/cargar_postgres.sh si el 5432 está ocupado
```

El script enciende PostgreSQL 18 con `docker compose`, crea la base `autos_cssj` y ejecuta en orden los scripts de `sql/01_carga/`. Después crea la vista materializada y la fact particionada del Hito 2, y muestra los conteos. Si la base ya tiene datos, se detiene (para recrearla: `FORZAR=1 ./scripts/cargar_postgres.sh`). Resultado esperado:

| Tabla | Filas |
|---|---|
| bronze.vehiculos_raw | 426,880 |
| silver.publicaciones / silver.rechazos | 383,097 / 43,783 |
| gold.dim_fecha · dim_ubicacion · dim_vehiculo · dim_especificacion · dim_condicion | 32 · 426 · 19,610 · 15,694 · 45 |
| gold.fact_publicacion | 383,097 |
| gold.mv_precio_tipo_marca | 352 |
| gold.fact_publicacion_estado (51 particiones) | 383,097 |

Conexión: `localhost:5432`, base `autos_cssj`, usuario `estudiante`, contraseña `uip2026` (credenciales de laboratorio, solo para uso local).

### 3. Consultas y optimización

Abrir `sql/02_consultas/01_consultas.sql` en DBeaver o psql y ejecutar cada consulta. `02_optimizacion.sql` tiene cada consulta en su versión antes y después con `EXPLAIN (ANALYZE, BUFFERS)`, y `03_particion_estado.sql` muestra el *partition pruning*. Ejemplo con psql:

```bash
docker compose exec -T postgres psql -U estudiante -d autos_cssj < sql/02_consultas/01_consultas.sql
```

### 4. PySpark, DuckDB y gráficos

Los notebooks no necesitan PostgreSQL: leen `data/vehicles.csv` y comparan sus resultados con `resultados/postgres/`.

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cd notebooks
jupyter nbconvert --to notebook --execute --inplace 01_spark_duckdb.ipynb       # unos 2 minutos
jupyter nbconvert --to notebook --execute --inplace 02_hallazgos_graficos.ipynb
```

`01_spark_duckdb.ipynb` lee el CSV completo con Spark, lo limpia con las mismas reglas del Hito 1 y comprueba que Spark obtiene exactamente las mismas cifras que PostgreSQL (rechazos por regla, filas, VIN, sumas de precio y millaje). También calcula C6, C2 y C4 con joins, ventanas y `rollup`, verifica que coinciden fila por fila con PostgreSQL, interpreta el plan físico de C6 y repite todo en DuckDB midiendo tiempos.

## Resultados principales

- **Comprar o vender por estado (C6, años 2015 a 2018):** un sedán cuesta 12,995 USD de mediana en Iowa y 24,590 USD en West Virginia, frente a 18,546 USD en todo el país. Una pickup cuesta 29,990 USD en Tennessee, Minnesota y Louisiana y 42,997 USD en Oregon (32,995 USD en el país).
- **Millaje y condición (C2):** en condición *good*, la mediana baja de 29,990 USD (menos de 50,000 millas) a 5,200 USD (150,000 millas o más). El millaje pesa más que la condición declarada.
- **Depreciación (C4):** Mazda, Chrysler, Honda y Kia pierden más del 11 % de su precio promedio por año de antigüedad; Ram pierde 5.9 %.
- **Optimización (PostgreSQL):** C3 pasó de 1,011.9 ms a 162.0 ms al reescribirla, y C1 de 593.7 ms a 0.497 ms con una vista materializada. La consulta de un estado lee 217 bloques en la tabla particionada contra 9,459 en la original.
- **Spark y DuckDB:** con este tamaño (1.45 GB en una máquina de 4 núcleos), DuckDB es más rápido en todas las etapas; Spark se justifica en el escenario de 100 veces más datos repartidos entre varios nodos.
