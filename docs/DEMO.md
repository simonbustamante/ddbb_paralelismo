# Guion de la demo

Demo en vivo dentro de la presentación de 15 minutos. El notebook completo tarda de 3 a 6 minutos, así que se ejecuta **antes** de la clase y en la demo solo se corren las celdas rápidas (las de PostgreSQL responden en menos de 1 s).

## Antes de la clase (unos 10 minutos)

1. Encender Docker y la base del proyecto (puerto 5433):
   ```bash
   cd "/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/PROYECTO FINAL/autos_cssj"
   docker compose up -d
   ```
2. Activar el entorno de Python y ejecutar el notebook completo una vez, para que todas las salidas queden guardadas:
   ```bash
   source /home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/.venv/bin/activate
   cd notebooks
   jupyter nbconvert --to notebook --execute --inplace proyecto_completo.ipynb
   ```
3. Abrir `notebooks/proyecto_completo.ipynb` en VS Code y elegir el kernel **Python (autos_cssj)** (Select Kernel → Jupyter Kernel). El kernel usa `SEMANA4/.venv`.
4. En DBeaver, dejar abierta una conexión a `localhost:5433`, base `autos_cssj`, usuario `estudiante`, contraseña `uip2026`.
5. Tener abiertos el PDF del informe y la presentación (`docs/`).

## Durante la demo (2 a 3 minutos, cada uno en su parte)

| Quién | Qué mostrar | Celda del notebook | Qué decir |
|---|---|---|---|
| Celina | Conteos de bronze, silver y gold, y las restricciones PK, FK y CHECK | Sección 1, "Verificación de la carga" | 426,880 → 383,097 anuncios; 43,783 rechazos con su motivo |
| José | Ejecutar C6 en vivo | Sección 2, C6 | 21 filas en menos de 1 s, `igual al Hito 2: True` |
| José | C1 antes y después | Sección 3.2 | `Sort Method: external merge Disk` contra `Seq Scan on mv_precio_tipo_marca`; de unos 580 ms a 0.3 ms |
| Simón | Consulta de Texas con y sin partición | Sección 3.3 | 217 bloques en la tabla particionada; unas 7 veces más rápida |
| Edgar | Verificación de Spark, plan de C6 y tiempos contra DuckDB | Sección 4 (salidas ya ejecutadas) | 14 cifras iguales a PostgreSQL; AQE quitó un shuffle; DuckDB más rápido en una máquina |

Las celdas de Spark tardan de 15 a 25 segundos cada una: en la demo se muestran sus salidas, no se vuelven a ejecutar.

## Plan B

Si falla Docker, la red o el proyector, el notebook guardado ya tiene todas las salidas, y el informe en PDF tiene las mismas cifras.

## Después

```bash
cd "/home/sabb/Documents/MASTER_UIP_DATOS/SISTEMAS_GESTION_BD/SEMANA4/PROYECTO FINAL/autos_cssj"
docker compose stop        # apaga sin borrar datos (no usar down -v: borra la base)
deactivate
```
