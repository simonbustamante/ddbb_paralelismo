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
docker-compose.yml          PostgreSQL 18 (puerto 5432)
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
  proyecto_completo.ipynb     todo el proyecto de principio a fin: carga, C1-C6, optimización,
                              partición, PySpark, plan de C6, DuckDB y gráficos
resultados/postgres/        resultados de C1 a C6 en PostgreSQL (referencia)
resultados/spark/           resultados de Spark (iguales a PostgreSQL) y tiempos Spark vs DuckDB
graficos/                   6 gráficos PNG
docs/DEMO.md                guion de la demo (el informe y la presentación se entregan aparte)
```

Para la presentación hay un guion paso a paso de la demo en [docs/DEMO.md](docs/DEMO.md).

## Cómo reproducir

Requisitos: Docker con Compose, Python 3.12, Java 17 (`sudo apt install openjdk-17-jre-headless`), unos 4 GB libres en disco y 8 GB de RAM.

1. **Datos:** descargar el dataset y dejarlo en `data/vehicles.csv` ([data/README.md](data/README.md)).
2. **Entorno de Python:**
   ```bash
   python3 -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   ```
3. **Todo el proyecto en un notebook:** abrir `notebooks/proyecto_completo.ipynb` y ejecutar todas las celdas, o desde la terminal:
   ```bash
   cd notebooks
   jupyter nbconvert --to notebook --execute --inplace proyecto_completo.ipynb
   ```
   El notebook enciende PostgreSQL 18 con `docker compose`, carga la base si está vacía y sigue las secciones del enunciado. Tarda unos 3 minutos con la base cargada y unos 6 si la carga desde cero. Para recrear la base aunque ya tenga datos: `RECARGAR=1 jupyter nbconvert ...` (o `RECARGAR = True` en la primera celda).

| Sección del notebook | Qué hace | Verificación |
|---|---|---|
| 1. Modelo y carga | `scripts/cargar_postgres.sh`: bronze → silver → gold, vista materializada y fact particionada | conteos de cada tabla y restricciones PK, FK y CHECK |
| 2. Consultas | C1 a C6 desde `sql/02_consultas/01_consultas.sql` | resultados idénticos a `resultados/postgres/` |
| 3. Optimización y partición | `EXPLAIN (ANALYZE, BUFFERS)` antes y después de C3 y C1 (mediana de 3); consulta de Texas con y sin partición | mismas filas antes y después |
| 4. Spark y DuckDB | Spark rehace bronze, silver y gold en Parquet desde el CSV (sin PostgreSQL), calcula C6, C2 y C4 sobre gold y muestra el plan de C6; DuckDB compara tiempos con Spark | DuckDB se conecta a PostgreSQL y compara con Spark: 14 cifras de silver, filas de las 8 tablas, contenido de gold y C6, C2, C4 (0 diferencias) |
| 5. Hallazgos | 6 gráficos en `graficos/` | |

### Solo la base de datos

```bash
./scripts/cargar_postgres.sh
```

Enciende PostgreSQL 18 y ejecuta en orden los scripts de `sql/01_carga/`. Después crea la vista materializada y la fact particionada del Hito 2 y muestra los conteos. Si la base ya tiene datos, se detiene (para recrearla: `FORZAR=1 ./scripts/cargar_postgres.sh`). Resultado esperado:

| Tabla | Filas |
|---|---|
| bronze.vehiculos_raw | 426,880 |
| silver.publicaciones / silver.rechazos | 383,097 / 43,783 |
| gold.dim_fecha · dim_ubicacion · dim_vehiculo · dim_especificacion · dim_condicion | 32 · 426 · 19,610 · 15,694 · 45 |
| gold.fact_publicacion | 383,097 |
| gold.mv_precio_tipo_marca | 352 |
| gold.fact_publicacion_estado (51 particiones) | 383,097 |

Conexión para DBeaver o psql: `localhost:5432`, base `autos_cssj`, usuario `estudiante`, contraseña `uip2026` (credenciales de laboratorio, solo para uso local). Para apagar sin perder datos: `docker compose stop`.

## Resultados principales

- **Comprar o vender por estado (C6, años 2015 a 2018):** un sedán cuesta 12,995 USD de mediana en Iowa y 24,590 USD en West Virginia, frente a 18,546 USD en todo el país. Una pickup cuesta 29,990 USD en Tennessee, Minnesota y Louisiana y 42,997 USD en Oregon (32,995 USD en el país).
- **Millaje y condición (C2):** en condición *good*, la mediana baja de 29,990 USD (menos de 50,000 millas) a 5,200 USD (150,000 millas o más). El millaje pesa más que la condición declarada.
- **Depreciación (C4):** Mazda, Chrysler, Honda y Kia pierden más del 11 % de su precio promedio por año de antigüedad; Ram pierde 5.9 %.
- **Optimización (PostgreSQL):** C3 pasó de 1,011.9 ms a 162.0 ms al reescribirla, y C1 de 593.7 ms a 0.497 ms con una vista materializada. La consulta de un estado lee 217 bloques en la tabla particionada contra 9,459 en la original.
- **Spark y DuckDB:** con este tamaño (1.45 GB en una máquina de 4 núcleos), DuckDB es más rápido en todas las etapas; Spark se justifica en el escenario de 100 veces más datos repartidos entre varios nodos.
