# NGBoost vs GLM y GAMLSS: predicción probabilística de viajes de EcoBici

Trabajo final de **Enfoque Estadístico del Aprendizaje (EEA)**, Maestría en Data Mining, UBA, 2026.

**Pregunta:** ¿cuántos viajes saldrán de una estación de EcoBici en un día dado, y con qué incertidumbre?

**Hipótesis:** la variabilidad de la demanda diaria no es constante: depende de la estación, el día y el clima.
Los modelos que estiman la dispersión en función de las covariables (GAMLSS y NGBoost) deberían dar
predicciones probabilísticas mejor calibradas que un GLM con dispersión fija.

## Datos

| Fuente | Uso |
| --- | --- |
| [Recorridos realizados EcoBici 2024 y 2025](https://data.buenosaires.gob.ar/dataset/bicicletas-publicas) | Viajes individuales, contados por estación de origen y día |
| [Open-Meteo, clima histórico](https://open-meteo.com/en/docs/historical-weather-api) | Temperatura, precipitación y viento diarios en CABA |
| [ArgentinaDatos, feriados](https://api.argentinadatos.com) | Feriados nacionales, incluidos los puente |
| [Barrios de CABA](https://data.buenosaires.gob.ar/dataset/barrios) | Límites de los barrios, solo para el mapa de las estaciones |

El dataset final tiene **21 estaciones × 731 días = 15.351 filas**. Las estaciones salen de un sorteo
estratificado por nivel de demanda (7 alta, 7 media, 7 baja) entre las 324 que funcionaron sin
interrupciones de una semana o más durante 2024 y 2025.

| Partición | Período | Uso |
| --- | --- | --- |
| entrenamiento | 2024 sin la última semana de cada mes | Ajuste de NGBoost mientras se eligen sus iteraciones |
| validacion | 2024, últimos 7 días de cada mes | Elegir las iteraciones de NGBoost; luego todos los modelos se entrenan con todo 2024 |
| test | todo 2025 | Comparación final de los modelos |

**Covariables de los modelos:** estación, mes, día de la semana, feriado, temperatura máxima, milímetros de
lluvia y viento. Las demás columnas son descriptivas, porque se deducen de las anteriores: `grupo_demanda` y las
coordenadas salen de la estación, `llovio` (1 mm o más) de `precip_mm`, y `laborable` del día y el feriado.
Se usan en el análisis exploratorio y para comparar resultados por subgrupo.

## Cómo reproducirlo

Abrí `ngboost-ecobici.Rproj` en RStudio para que las rutas funcionen.

**1. Armar el dataset** (R ≥ 4.3, con `data.table` y `jsonlite`):

```r
source("R/01_descarga.R")              # baja viajes (~380 MB), clima, feriados y barrios a data/raw/
source("R/02_limpieza.R")              # limpia los viajes y cuenta por estación y día
source("R/03_tabla_estacion_dia.R")    # completa los ceros y une clima y feriados
source("R/04_seleccion_estaciones.R")  # sorteo de las 21 estaciones y dataset final
```

Resultado: `data/processed/dataset_final.csv`.

**2. Entorno de Python para NGBoost.** NGBoost se usa desde R con `reticulate`. Con
[uv](https://docs.astral.sh/uv/), desde la carpeta del repositorio:

```
uv venv .venv --python 3.12
uv pip install --python .venv -r python/requirements.txt
```

`ngboost` no trae la Binomial Negativa: está definida en `python/ngb_negbin.py`, con su log score,
gradiente e información de Fisher.

**3. Los notebooks**, en orden. Se pueden correr celda por celda en RStudio. Paquetes de R:
`ggplot2`, `GGally`, `MASS`, `gamlss`, `reticulate`.

| Notebook | Contenido |
| --- | --- |
| `notebooks/01_dataset.Rmd` | Las columnas, las 7 features, las 21 estaciones y las particiones |
| `notebooks/02_eda.Rmd` | Análisis exploratorio de 2024: correlaciones, sobredispersión, dispersión por subgrupo |
| `notebooks/03_modelos.Rmd` | Ajuste de GLM Poisson, GLM Binomial Negativa, GAMLSS NBI y NGBoost |
| `notebooks/04_evaluacion.Rmd` | Comparación en 2025: log score, CRPS, cobertura, PIT, ejemplo de Congreso |

El 04 usa las predicciones que guarda el 03. Los gráficos quedan también en `output/eda/` y
`output/evaluacion/`, para usarlos en las diapositivas.

## Limpieza: decisiones y por qué

- **Formatos distintos entre años.** 2025 agrega el sufijo `BAEcobici` a los ids y trae la duración como
  texto con separador de miles. Se unifican en `02_limpieza.R`.
- **Las estaciones se unen por id interno, no por el número del nombre.** Hay números públicos repetidos
  ("023 - Suipacha" y "023 - ALMAGRO") y estaciones renumeradas. El id interno coincide en ambos años
  para 388 estaciones, con el mismo nombre y casi la misma ubicación.
- **Viajes de menos de 60 segundos fuera.** El archivo de 2025 ya no los incluye; en 2024 eran el 9%.
  Se aplica el mismo corte a ambos años para que sean comparables. También se sacan los viajes de más de 24 h.
- **Los días sin viajes son ceros reales.** Se completan en la tabla estación × día. Para no confundir
  un cierre con demanda baja, solo entran al sorteo estaciones sin rachas de 7 o más días sin viajes.

| Paso | Viajes que quedan | Viajes descartados |
| --- | ---: | ---: |
| Viajes leídos (2024 + 2025) | 6.715.466 | |
| Sin id duplicado | 6.715.465 | 1 |
| Duración de al menos 60 s | 6.391.077 | 324.388 |
| Duración de hasta 24 h | 6.389.992 | 1.085 |

## Estructura

```
R/          scripts del dataset (01-04) y estilo de los gráficos (tema.R)
data/raw/   datos crudos (no se suben: se descargan con 01)
data/processed/  tablas intermedias y dataset final (no se suben: se regeneran con 02-04)
notebooks/  notebooks narrados: dataset, EDA, modelos y evaluación
python/     Binomial Negativa para NGBoost y versiones de Python
output/     resúmenes y gráficos
```
