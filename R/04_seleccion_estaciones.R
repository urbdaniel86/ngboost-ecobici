# =============================================================================
# 04_seleccion_estaciones.R
# Elige las 20 estaciones del trabajo con un sorteo estratificado por nivel de
# demanda y arma el dataset final, con la partición entrenamiento/validación/test.
#
# Criterios de elegibilidad (las dos condiciones a la vez):
#   1. Funcionó de punta a punta: primer viaje a más tardar el 15/01/2024 y
#      último viaje no antes del 15/12/2025.
#   2. Ninguna racha de 7 o más días seguidos sin viajes en ningún año.
#      En la inspección, la racha máxima típica es de 2-3 días; una semana
#      completa en cero indica casi seguro un cierre, no demanda baja. Así los
#      ceros que quedan en la tabla son ceros reales.
#
# Sorteo: las elegibles se ordenan por viajes promedio por día en 2024 y se
# cortan en terciles (baja, media, alta). Se sortean 7 de demanda alta, 7 de
# media y 6 de baja, con semilla fija para que el resultado sea reproducible.
#
# Salidas: data/processed/dataset_final.csv
#          output/estaciones_seleccionadas.csv
# =============================================================================

library(data.table)

tabla        <- fread("data/processed/tabla_estacion_dia.csv")
elegibilidad <- fread("data/processed/elegibilidad_estaciones.csv")
tabla[, fecha := as.IDate(fecha)]
elegibilidad[, `:=`(primer_dia = as.IDate(primer_dia), ultimo_dia = as.IDate(ultimo_dia))]

# --- Elegibilidad -------------------------------------------------------------
elegibles <- elegibilidad[
  primer_dia <= as.IDate("2024-01-15") &
  ultimo_dia >= as.IDate("2025-12-15") &
  racha_ceros_2024 < 7 & racha_ceros_2025 < 7
]
message(sprintf("Estaciones totales: %d | elegibles: %d",
                nrow(elegibilidad), nrow(elegibles)))

# --- Terciles de demanda (solo con 2024, el período de entrenamiento) ----------
cortes <- quantile(elegibles$media_2024, c(0, 1/3, 2/3, 1))
elegibles[, grupo_demanda := cut(media_2024, cortes, include.lowest = TRUE,
                                 labels = c("baja", "media", "alta"))]
print(elegibles[, .(estaciones = .N, min = min(media_2024), max = max(media_2024)),
                by = grupo_demanda][order(grupo_demanda)])

# --- Sorteo estratificado ---------------------------------------------------------
set.seed(2026)
cupos <- c(alta = 7, media = 7, baja = 6)
seleccion <- elegibles[, .SD[sample(.N, cupos[as.character(grupo_demanda)])],
                       by = grupo_demanda]
setorder(seleccion, grupo_demanda, -media_2024)
fwrite(seleccion[, .(id_estacion, nombre, grupo_demanda, lat, lon,
                     media_2024 = round(media_2024, 1), media_2025 = round(media_2025, 1))],
       "output/estaciones_seleccionadas.csv")

# --- Dataset final ------------------------------------------------------------------
final <- tabla[id_estacion %in% seleccion$id_estacion]
final <- seleccion[, .(id_estacion, estacion = nombre, grupo_demanda, lat, lon)][
  final, on = "id_estacion"]

# Partición temporal: entrenar con 2024 (validación = oct-dic, solo para elegir
# las iteraciones de NGBoost) y evaluar con todo 2025.
final[, particion := fifelse(anio == 2025, "test",
                     fifelse(mes >= 10, "validacion", "entrenamiento"))]

setcolorder(final, c("id_estacion", "estacion", "grupo_demanda", "lat", "lon",
                     "fecha", "anio", "mes", "dia_semana", "laborable", "feriado",
                     "temp_max", "temp_min", "precip_mm", "llovio", "viento_max",
                     "particion", "n_viajes"))
setorder(final, id_estacion, fecha)
fwrite(final, "data/processed/dataset_final.csv")

message(sprintf("Dataset final: %d estaciones x %d días = %d filas.",
                uniqueN(final$id_estacion), uniqueN(final$fecha), nrow(final)))
