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

El dataset final tiene **20 estaciones × 731 días = 14.620 filas**. Las estaciones salen de un sorteo
estratificado por nivel de demanda (7 alta, 7 media, 6 baja) entre las 324 que funcionaron sin
interrupciones de una semana o más durante 2024 y 2025.

| Partición | Período | Uso |
| --- | --- | --- |
| entrenamiento | ene-sep 2024 | Ajuste de los modelos |
| validacion | oct-dic 2024 | Elegir las iteraciones de NGBoost; luego se reentrena con todo 2024 |
| test | todo 2025 | Comparación final de los modelos |

## Cómo reproducirlo

Desde la carpeta del repositorio, en R (≥ 4.3), con `data.table`, `jsonlite` y `ggplot2` instalados:

```r
source("R/01_descarga.R")              # baja viajes (~380 MB), clima y feriados a data/raw/
source("R/02_limpieza.R")              # limpia los viajes y cuenta por estación y día
source("R/03_tabla_estacion_dia.R")    # completa los ceros y une clima y feriados
source("R/04_seleccion_estaciones.R")  # sorteo de las 20 estaciones y dataset final
```

Resultado: `data/processed/dataset_final.csv`.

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
R/          scripts numerados, en el orden en que se corren
data/raw/   datos crudos (no se suben: se descargan con 01)
data/processed/  tablas intermedias y dataset final (no se suben: se regeneran con 02-04)
output/     resúmenes y gráficos
notebook/   notebook narrado para los videos (próximamente)
```
