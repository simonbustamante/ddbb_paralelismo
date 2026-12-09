# Guion de la demo

La presentación es la demo: las diapositivas explican el alto nivel y, en cada paso, una barra **"▶ Ahora en …"** indica a qué herramienta pasar (terminal, DBeaver o VS Code), qué ejecutar y el resultado esperado. Este guion sigue el mismo orden, diapositiva por diapositiva.

Todo está en la carpeta `PROYECTO FINAL`:

```
PROYECTO FINAL/
  autos_cssj/                  repositorio: se trabaja desde aquí
    docker-compose.yml         PostgreSQL 18 en el puerto 5432
    scripts/cargar_postgres.sh carga bronze -> silver -> gold
    scripts/exportar_resultados.sh  guarda C1-C6 en resultados/postgres/
    sql/01_carga/              scripts de las tres capas
    sql/02_consultas/          C1-C6, optimización, partición
    sql/demo_dbeaver.sql       los 7 bloques que se ejecutan en DBeaver
    notebooks/spark_duckdb.ipynb
    graficos/  docs/
  informe/                     informe en PDF
  presentacion/                esta presentación
```

---

## Preparación (antes de la clase, unos 15 minutos)

1. **Solo un PostgreSQL en el puerto 5432.** Si está encendido el del Lab 1, apagarlo:
   ```bash
   cd "/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA1/Lab1_Tienda_Istmo"
   docker compose stop postgres
   ```
2. **Ensayo general:** con la base cargada, dejar el notebook de Spark ejecutado, para tener todas sus salidas guardadas como respaldo:
   ```bash
   cd "/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/PROYECTO FINAL/autos_cssj"
   docker compose up -d
   source ~/.venvs/autos_cssj/bin/activate
   cd notebooks && jupyter nbconvert --to notebook --execute --inplace spark_duckdb.ipynb && cd ..
   ```
3. **Apagar el contenedor** para levantarlo en vivo en el paso 1:
   ```bash
   docker compose stop
   ```
4. **Abrir las herramientas:**
   - Una terminal en `PROYECTO FINAL`, con letra grande (Ctrl + `+`).
   - DBeaver con la conexión `autos_cssj` (localhost, 5432, usuario `estudiante`, contraseña `uip2026`) y el archivo `autos_cssj/sql/demo_dbeaver.sql` abierto (File → Open File) y asociado a esa conexión.
   - VS Code con `autos_cssj/notebooks/spark_duckdb.ipynb` y el kernel **Python (autos_cssj)**.
   - La presentación en modo presentador (las notas del orador tienen el tiempo de cada diapositiva).

---

## Durante la presentación

La presentación es el guion. Cada integrante presenta **un solo bloque seguido** que empieza con la portada de su parte y termina con el aviso **"Siguiente: …"**. Las diapositivas muestran el alto nivel; cuando aparece la barra oscura **"▶ Ahora en …"**, se pasa a esa herramienta, se ejecuta lo indicado y se vuelve a la presentación. Las notas del orador de cada diapositiva dicen qué decir (DECIR), qué hacer (HACER) y cómo seguir (LUEGO).

| # | Diapositiva | Quién | Tiempo | ▶ Ahora en | Qué ejecutar | Resultado |
|---|---|---|---|---|---|---|
| 1 | Portada | Simón | 0:20 | | | |
| 2 | Contexto · El dataset | Simón | 0:50 | | | Fuente, qué es una fila, tamaño, período y la pregunta |
| 3 | Construimos el proyecto en vivo, en 4 partes | Simón | 0:30 | | | |
| 4 | Paso 1 · Levantar el contenedor | Simón | 0:40 | Terminal | `cd autos_cssj` · `docker compose up -d` · `docker compose ps` | `autos_cssj-postgres-1 running`, `0.0.0.0:5432->5432/tcp` |
| 5 | Paso 2 · Cargar todo con un solo script | Simón | 0:40 | Terminal | `FORZAR=1 ./scripts/cargar_postgres.sh && ./scripts/exportar_resultados.sh` (dejarlo corriendo, unos 3 min) | `== 2. Bronze` … al final, conteos y `Listo.` |
| 6 | Mientras carga · Cómo viene el CSV crudo | Simón | 0:50 | | | Un anuncio real y los problemas: 32,895 con precio 0, 40.8 % sin condición, 37.7 % sin VIN, 166,557 con VIN repetido → **Siguiente: Celina** |
| 7 | Parte 2 · Celina | Celina | 0:10 | | | |
| 8 | Paso 3 · Conectar DBeaver | Celina | 0:30 | DBeaver | conectar `autos_cssj` · File → Open File → `sql/demo_dbeaver.sql` | esquemas bronze, silver y gold |
| 9 | Mientras carga · Arquitectura medallion y reglas de calidad | Celina | 1:00 | | | |
| 10 | Mientras carga · Modelo estrella | Celina | 0:50 | | | |
| 11 | Paso 4 · Verificar la carga | Celina | 0:50 | DBeaver | esperar `Listo.` en la terminal · **bloques 1 y 2** (Ctrl+Enter) | 426,880 · 383,097 · 43,783 · 383,097; R3 con 42,062 → **Siguiente: José** |
| 12 | Parte 3 · José | José | 0:10 | | | |
| 13 | Paso 5 · Consultas C1 a C6 | José | 0:50 | DBeaver | **bloque 3** (C6) | 21 filas; sedán: comprar en Iowa 12,995, vender en West Virginia 24,590 |
| 14 | Paso 6 · Optimización | José | 1:00 | DBeaver | **bloques 4 y 5** (C1 antes y después) | `Sort Method: external merge Disk: 7776kB`, unos 600 ms → `Seq Scan on mv_precio_tipo_marca`, menos de 1 ms |
| 15 | Paso 7 · Partición por estado | José | 0:50 | DBeaver | **bloques 6 y 7** (Texas) | solo `fact_publicacion_estado_tx`, `Buffers: shared hit=217`, unos 5 ms; original unos 45 ms |
| 16 | Paso 7 · Cuántos nodos y qué pasa si se caen (teórica, con evidencia del Lab 3) | José | 1:00 | | | → **Siguiente: Edgar** |
| 17 | Parte 4 · Edgar | Edgar | 0:10 | | | |
| 18 | Paso 8 · Spark rehace la arquitectura medallion | Edgar | 0:40 | VS Code | `notebooks/spark_duckdb.ipynb` → **Run All** (unos 2 min; incluye verificación, tiempos y gráficos). En Jupyter: Run → Run All Cells | `Gold escrito`: 32 · 426 · 19,610 · 15,694 · 45 · fact 383,097 |
| 19 | Paso 8 · Plan de C6 | Edgar | 0:30 | VS Code | salida de la sección 5 | `BroadcastHashJoin` (×3 con las dimensiones), `Exchange`, `AQEShuffleRead`, `Window` |
| 20 | Paso 9 · DuckDB verifica Spark contra PostgreSQL | Edgar | 0:40 | VS Code | tablas de la sección 6 (6.1 a 6.4) | `14 de 14 cifras iguales`; filas iguales en las 8 tablas; `solo en PostgreSQL 0 · solo en Spark 0` en gold y en C6, C2, C4 |
| 21 | Paso 9 · Spark contra DuckDB (tiempos) | Edgar | 0:30 | VS Code | última tabla de la sección 7 | DuckDB más rápido en todas las etapas |
| 22 | Paso 10 · Qué mueve el precio | Edgar | 0:30 | VS Code | sección 8: G1 y G2 (también en `graficos/`) | "good" 29,990 → 5,200 USD; Mazda 11.5 % por año, Ram 5.9 % |
| 23 | Paso 10 · Dónde comprar y vender | Edgar | 0:30 | VS Code | sección 8: G3 y G4 | estado más barato y más caro de cada tipo |
| 24 | Recomendaciones | Edgar | 0:30 | | | |
| 25 | Preguntas | todos | 5:00 | | | |

Total sin preguntas: 15:00 · **Simón** 1 a 6 (3:50) → **Celina** 7 a 11 (3:20) → **José** 12 a 16 (3:50) → **Edgar** 17 a 24 (4:00).

**Si la carga del paso 2 no terminó al llegar al paso 4:** seguir hablando y ejecutar los bloques cuando la terminal diga `Listo.` (entre el paso 2 y el 4 hay unos 3:20 de diapositivas y la carga tarda unos 3 minutos).

**Mientras Spark corre en el paso 8:** las celdas que todavía no se ejecutaron conservan las salidas del ensayo, así que el plan (sección 5), la verificación (sección 6) y los tiempos (sección 7) se pueden mostrar aunque Spark no haya llegado ahí.

## Plan B

- **Docker no arranca o la carga falla:** mostrar los resultados en el informe (conteos, C1 a C6, planes y partición) y seguir con el notebook guardado del ensayo, que tiene todas las salidas de Spark y DuckDB.
- **Spark falla:** mostrar las salidas guardadas de la sección 4.
- **Falla el equipo o el proyector:** el informe en PDF (`PROYECTO FINAL/informe/`) tiene todas las cifras.

## Al terminar

```bash
cd "/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/PROYECTO FINAL/autos_cssj"
docker compose stop        # apaga sin borrar datos (no usar "down -v": borra la base)
deactivate
```
