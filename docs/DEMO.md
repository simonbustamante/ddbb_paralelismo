# Guion de la demo

La presentación es la demo: cada paso tiene una diapositiva con la explicación de alto nivel y un recuadro oscuro con **lo que hay que ejecutar en ese momento**, más un recuadro verde con **lo que debe verse**. Este guion sigue el mismo orden, diapositiva por diapositiva.

Todo está en la carpeta `PROYECTO FINAL`:

```
PROYECTO FINAL/
  autos_cssj/                  repositorio: se trabaja desde aquí
    docker-compose.yml         PostgreSQL 18 en el puerto 5432
    scripts/cargar_postgres.sh carga bronze -> silver -> gold
    sql/01_carga/              scripts de las tres capas
    sql/02_consultas/          C1-C6, optimización, partición
    sql/demo_dbeaver.sql       los 7 bloques que se ejecutan en DBeaver
    notebooks/proyecto_completo.ipynb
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
2. **Ensayo general:** dejar el notebook ejecutado completo, para tener todas las salidas guardadas como respaldo:
   ```bash
   cd "/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/PROYECTO FINAL/autos_cssj"
   docker compose up -d
   source ~/.venvs/autos_cssj/bin/activate
   cd notebooks && jupyter nbconvert --to notebook --execute --inplace proyecto_completo.ipynb && cd ..
   ```
3. **Apagar el contenedor** para levantarlo en vivo en el paso 1:
   ```bash
   docker compose stop
   ```
4. **Abrir las herramientas:**
   - Una terminal en `PROYECTO FINAL`, con letra grande (Ctrl + `+`).
   - DBeaver con la conexión `autos_cssj` (localhost, 5432, usuario `estudiante`, contraseña `uip2026`) y el archivo `autos_cssj/sql/demo_dbeaver.sql` abierto (File → Open File) y asociado a esa conexión.
   - VS Code con `autos_cssj/notebooks/proyecto_completo.ipynb` y el kernel **Python (autos_cssj)**.
   - La presentación en modo presentador (las notas del orador tienen el tiempo de cada diapositiva).

---

## Durante la presentación

| # | Diapositiva | Quién | Tiempo | Qué ejecutar | Qué debe verse |
|---|---|---|---|---|---|
| 1 | Portada | Simón | 0:20 | | |
| 2 | Recorrido | Simón | 0:50 | | Los 10 pasos y la carpeta del proyecto |
| 3 | **Paso 1** · Levantar el contenedor | Simón | 0:40 | Terminal:<br>`cd autos_cssj`<br>`docker compose up -d`<br>`docker compose ps` | `autos_cssj-postgres-1 running`<br>`0.0.0.0:5432->5432/tcp` |
| 4 | **Paso 2** · Cargar las tres capas | Simón | 0:40 | Terminal:<br>`FORZAR=1 ./scripts/cargar_postgres.sh`<br>(se deja corriendo, unos 3 minutos) | `== 2. Bronze`… y, al final, los conteos y `Listo.` |
| 5 | Mientras carga · La pregunta y los datos | Simón | 1:00 | | |
| 6 | **Paso 3** · Conectar DBeaver | Celina | 0:30 | DBeaver: conectar `autos_cssj` y mostrar `sql/demo_dbeaver.sql` | Conexión activa; esquemas bronze, silver y gold |
| 7 | Mientras carga · Qué hace cada capa | Celina | 1:10 | | |
| 8 | Mientras carga · Modelo estrella | Celina | 0:50 | (opcional) DBeaver: gold → clic derecho → View Diagram | El diagrama de la fact y sus 5 dimensiones |
| 9 | **Paso 4** · Verificar la carga | Celina | 0:50 | Esperar `Listo.` en la terminal. DBeaver: **bloques 1 y 2** (Ctrl+Enter) | 426,880 · 383,097 · 43,783 · 383,097; R3 con 42,062 |
| 10 | **Paso 5** · Consultas C1 a C6 | José | 1:00 | DBeaver: **bloque 3** (C6) | 21 filas; sedán comprar IA 12,995, vender WV 24,590 |
| 11 | **Paso 6** · Optimización | José | 1:10 | DBeaver: **bloques 4 y 5** (C1 antes y después) | Antes: `Sort Method: external merge Disk: 7776kB`, unos 600 ms. Después: `Seq Scan on mv_precio_tipo_marca`, menos de 1 ms |
| 12 | **Paso 7** · Partición por estado | José | 1:00 | DBeaver: **bloques 6 y 7** (Texas) | Particionada: solo `fact_publicacion_estado_tx`, `Buffers: shared hit=217`, unos 5 ms. Original: unos 45 ms |
| 13 | Paso 7 · Réplicas y caída de un nodo | José | 1:00 | | (captura del Lab 3 en la diapositiva) |
| 14 | **Paso 8** · PySpark | Edgar | 0:50 | VS Code: en la primera celda de código de la sección 4, **Execute Cell and Below** (en Jupyter: Run → Run Selected Cell and All Below) (unos 2 minutos; incluye los gráficos de la sección 5) | `Filas: 426,880`; tabla de 14 cifras con `igual = True`; `filas distintas: 0` |
| 15 | Paso 8 · Plan de C6 | Edgar | 0:40 | Notebook: salida de la celda 4.4 | `BroadcastHashJoin`, `Exchange`, `AQEShuffleRead`, `Window` |
| 16 | **Paso 9** · DuckDB | Edgar | 0:30 | Notebook: última tabla de la celda 4.5 | Tiempos de Spark y DuckDB por etapa |
| 17 | **Paso 10** · Qué mueve el precio | Edgar | 0:40 | Notebook: sección 5, G1 y G2 | |
| 18 | Paso 10 · Dónde comprar y vender | Edgar | 0:40 | Notebook: sección 5, G3 | |
| 19 | Recomendaciones | Edgar | 0:40 | | |
| 20 | Preguntas | todos | 5:00 | | |

Total sin preguntas: 15:00. Cada integrante presenta un solo bloque seguido, sin volver: **Simón** (diapositivas 1 a 5: 3:30) → **Celina** (6 a 9: 3:20) → **José** (10 a 13: 4:10) → **Edgar** (14 a 19: 4:00).

**Si la carga del paso 2 no terminó al llegar al paso 4:** seguir con la diapositiva y ejecutar los bloques cuando la terminal diga `Listo.` (la carga tarda unos 3 minutos y entre el paso 2 y el 4 hay unos 3:30 de diapositivas).

**Si Spark tarda en el paso 8:** las salidas del ensayo quedaron guardadas; mostrar esas mientras termina.

## Plan B

- **Docker no arranca o la carga falla:** el notebook guardado del ensayo tiene las salidas de las secciones 1 a 3 (conteos, C1 a C6, planes y partición).
- **Spark falla:** mostrar las salidas guardadas de la sección 4.
- **Falla el equipo o el proyector:** el informe en PDF (`informe/` o `autos_cssj/docs/`) tiene todas las cifras.

## Al terminar

```bash
cd "/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/PROYECTO FINAL/autos_cssj"
docker compose stop        # apaga sin borrar datos (no usar "down -v": borra la base)
deactivate
```
