# Guion de la demo

La demo va en cuatro partes, en el orden del proyecto, y cada una usa la herramienta en la que mejor se ve:

| Parte | Herramienta | Quién | Tiempo |
|---|---|---|---|
| A. Levantar la base | Terminal (Docker) | Celina | 0:30 |
| B. Carga, consultas, optimización y partición | DBeaver (PostgreSQL) | Celina, José, Simón | 2:30 |
| C. Procesamiento paralelo | Notebook (PySpark y DuckDB) | Edgar | 1:30 |
| D. Hallazgos | Notebook (gráficos) | Celina y José | 0:30 |

La demo dura unos 5 minutos y sale del tiempo de las diapositivas: cada uno muestra su parte cuando llega a la diapositiva correspondiente, en lugar de explicarla solo con la lámina.

Rutas usadas:

```bash
REPO="/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/PROYECTO FINAL/autos_cssj"
VENV="/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/.venv"
```

---

## Preparación (antes de la clase, unos 15 minutos)

### P1. Dejar la base cargada y el notebook ejecutado

```bash
cd "$REPO"
docker compose up -d                       # PostgreSQL 18 en el puerto 5433
source "$VENV/bin/activate"
cd notebooks
jupyter nbconvert --to notebook --execute --inplace proyecto_completo.ipynb   # 3 a 6 minutos
```

El notebook carga la base si está vacía y deja guardadas todas las salidas (tablas, planes y gráficos).

### P2. Apagar la base para mostrar el arranque en vivo

```bash
cd "$REPO"
docker compose stop                        # apaga sin borrar datos
```

### P3. Abrir las herramientas

1. **Una terminal** en la carpeta del repositorio (`cd "$REPO"`), con letra grande (Ctrl + `+`).
2. **DBeaver** con una conexión PostgreSQL: host `localhost`, puerto `5433`, base `autos_cssj`, usuario `estudiante`, contraseña `uip2026`. Abrir el archivo `sql/demo_dbeaver.sql` (File → Open File) y asociarlo a esa conexión.
3. **VS Code** con `notebooks/proyecto_completo.ipynb` abierto y el kernel **Python (autos_cssj)** (Select Kernel → Jupyter Kernel).
4. **La presentación** y el informe (`docs/`), por si hay que volver a ellos.

---

## A. Levantar la base desde la terminal (Celina)

En la diapositiva 6 ("Carga reproducible en un paso"):

```bash
docker compose up -d
docker compose ps
```

Qué mostrar: el contenedor `autos_cssj-postgres-1` en estado `Up`, con `0.0.0.0:5433->5432/tcp`.

```bash
docker compose exec postgres pg_isready -U estudiante -d autos_cssj
```

Qué decir: "PostgreSQL 18 corre en Docker. La carga completa desde el CSV se hace con un solo script, `./scripts/cargar_postgres.sh`, y tarda unos 3.5 minutos; la dejamos hecha antes de la clase. La probamos desde cero en un contenedor nuevo y dio los mismos conteos y resultados."

(No ejecutar `cargar_postgres.sh` en vivo: tarda demasiado, y si la base ya tiene datos el script se detiene sin tocar nada.)

---

## B. PostgreSQL en DBeaver

Ejecutar cada bloque de `sql/demo_dbeaver.sql` con el cursor dentro del bloque y **Ctrl+Enter**. Los resultados de los `EXPLAIN` se leen mejor en la pestaña de texto o maximizando el panel de resultados.

| Bloque | Quién | Diapositiva | Qué mostrar | Qué decir |
|---|---|---|---|---|
| 1 · Conteos | Celina | 6 | bronze 426,880 · silver 383,097 · rechazos 43,783 · fact 383,097 | Las tres capas de la arquitectura medallion |
| 2 · Rechazos | Celina | 6 | R3 (precio menor a 500 USD) con 42,062 filas | Ninguna fila se borra: queda en `silver.rechazos` con su motivo |
| 3 · C6 | José | 7 | sedán: comprar en IA 12,995, vender en WV 24,590 | CTE en cuatro niveles, mediana nacional y por estado, `RANK()` en los dos sentidos |
| 4 · C1 antes | José | 8 | `Sort Method: external merge  Disk: 7776kB` y `Execution Time` de unos 600 ms | La mediana ordena 271,874 filas en disco en cada ejecución |
| 5 · C1 después | José | 8 | `Seq Scan on mv_precio_tipo_marca` y `Execution Time` menor a 1 ms | La vista materializada calcula la mediana una vez por carga |
| 6 · Texas particionada | Simón | 9 | Solo `fact_publicacion_estado_tx`, `Buffers: shared hit=217`, unos 6 ms | *Partition pruning*: lee solo la partición del estado |
| 7 · Texas original | Simón | 9 | Recorre toda la fact y la une con `dim_ubicacion`, unos 45 ms | Sin partición hay que leer los 383,097 anuncios |

Opcional (Celina, diapositiva 5): en el navegador de DBeaver, `autos_cssj → Schemas → gold → clic derecho → View Diagram` muestra el modelo estrella.

---

## C. PySpark y DuckDB en el notebook (Edgar)

El notebook ya está ejecutado (P1), así que todas las salidas están a la vista. Para correr celdas en vivo, Spark necesita que se hayan ejecutado antes las celdas de la sección 4 **en la misma sesión**: hacerlo justo antes de empezar la presentación con *Run All* sobre la sección 4 (unos 2 minutos), o mostrar solo las salidas guardadas.

| Diapositiva | Celda del notebook | Qué mostrar | Qué decir |
|---|---|---|---|
| 11 | **4.1 Bronze** (salida) | `Filas: 426,880 · particiones al leer: 1` | Spark lee el CSV completo; con `multiLine` lo lee en una sola partición, por eso lo pasa a Parquet |
| 11 | **4.2 Verificación contra PostgreSQL** (salida) | La tabla de 14 cifras con `igual = True` | Spark aplicó las mismas reglas R1 a R5 y llegó exactamente a lo mismo que PostgreSQL |
| 11 | **4.3** celda de C6: **ejecutar en vivo** (unos 5 s) | 21 filas y `filas distintas: 0` | Dos joins y tres ventanas; el mismo resultado que en DBeaver |
| 12 | **4.4 Plan físico de C6** (salida) | `BroadcastHashJoin`, `Exchange`, `AQEShuffleRead`, `Window` | Se lee de abajo hacia arriba; AQE cambió el lado transmitido y quitó un shuffle |
| 13 | **4.5 Comparación con DuckDB**, última tabla (salida) | Tiempos de Spark y DuckDB por etapa | DuckDB gana en una máquina; Spark se justifica con 100 veces más datos y varios nodos |

---

## D. Gráficos (Celina y José)

En el notebook, sección **5. Hallazgos**, bajar por las salidas ya generadas (también están como PNG en `graficos/`):

| Diapositiva | Gráfico | Quién | Qué decir |
|---|---|---|---|
| 14 | G1 y G2 | Celina | El millaje pesa más que la condición declarada; Mazda pierde 11.5 % por año y Ram 5.9 % |
| 15 | G3 y G4 | José | El estado más barato y el más caro de cada tipo; no hay un estado barato para todo |

---

## Plan B

- **Docker no arranca:** mostrar en el notebook las salidas guardadas de las secciones 1 a 3, que tienen los mismos conteos, resultados y planes.
- **Spark falla en vivo:** mostrar las salidas guardadas de la sección 4.
- **Falla el equipo o el proyector:** el informe en PDF (`docs/`) tiene todas las cifras.

## Al terminar

```bash
cd "$REPO"
docker compose stop        # apaga sin borrar datos (no usar "down -v": borra la base)
deactivate
```
