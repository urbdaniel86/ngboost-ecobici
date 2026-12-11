# =============================================================================
# 03_tabla_estacion_dia.R
# Arma la tabla estación x día completa (con los días sin viajes como 0),
# le une clima y feriados, y calcula para cada estación los indicadores que se
# usan después para decidir si es elegible para el sorteo.
#
# Entrada : data/processed/viajes_estacion_dia.csv, estaciones.csv,
#           data/raw/clima_caba.csv, data/raw/feriados.csv
# Salidas : data/processed/tabla_estacion_dia.csv  (todas las estaciones)
#           data/processed/elegibilidad_estaciones.csv
# =============================================================================

library(data.table)

conteos    <- fread("data/processed/viajes_estacion_dia.csv")
estaciones <- fread("data/processed/estaciones.csv")
clima      <- fread("data/raw/clima_caba.csv")
feriados   <- fread("data/raw/feriados.csv")
conteos[, fecha := as.IDate(fecha)]
clima[, fecha := as.IDate(fecha)]
feriados[, fecha := as.IDate(fecha)]

fechas <- seq(as.IDate("2024-01-01"), as.IDate("2025-12-31"), by = "day")

# --- Completar los ceros --------------------------------------------------------
# Un día sin viajes no figura en los datos, pero es un 0 real. Se completa la
# grilla estación x día para los 731 días; si una estación estuvo cerrada, esos
# ceros se detectan abajo (rachas largas) y la estación queda fuera del sorteo.
tabla <- CJ(id_estacion = estaciones$id_estacion, fecha = fechas)
tabla <- conteos[tabla, on = .(id_estacion, fecha)]
tabla[is.na(n_viajes), n_viajes := 0L]

# --- Indicadores de elegibilidad por estación ----------------------------------
racha_max_ceros <- function(x) {
  r <- rle(x == 0)
  if (any(r$values)) max(r$lengths[r$values]) else 0L
}
elegibilidad <- tabla[, .(
  primer_dia       = min(fecha[n_viajes > 0]),
  ultimo_dia       = max(fecha[n_viajes > 0]),
  dias_con_viajes  = sum(n_viajes > 0),
  media_2024       = mean(n_viajes[year(fecha) == 2024]),
  media_2025       = mean(n_viajes[year(fecha) == 2025]),
  racha_ceros_2024 = racha_max_ceros(n_viajes[year(fecha) == 2024]),
  racha_ceros_2025 = racha_max_ceros(n_viajes[year(fecha) == 2025])
), by = id_estacion]
elegibilidad <- estaciones[, .(id_estacion, nombre, lat, lon)][elegibilidad, on = "id_estacion"]
fwrite(elegibilidad, "data/processed/elegibilidad_estaciones.csv")

# --- Covariables de calendario y clima -------------------------------------------
tabla <- clima[tabla, on = "fecha"]
tabla[, `:=`(
  anio       = year(fecha),
  mes        = month(fecha),
  # wday(): 1 = domingo ... 7 = sábado (independiente del idioma de la compu)
  dia_semana = factor(c("domingo", "lunes", "martes", "miércoles", "jueves",
                        "viernes", "sábado")[wday(fecha)],
                      levels = c("lunes", "martes", "miércoles", "jueves",
                                 "viernes", "sábado", "domingo")),
  feriado    = fecha %in% feriados$fecha,
  llovio     = precip_mm >= 1           # día de lluvia: al menos 1 mm
)]
tabla[, laborable := !feriado & !(wday(fecha) %in% c(1, 7))]   # 1 = domingo, 7 = sábado
setcolorder(tabla, c("id_estacion", "fecha", "anio", "mes", "dia_semana",
                     "laborable", "feriado", "temp_max", "temp_min",
                     "precip_mm", "llovio", "viento_max", "n_viajes"))
fwrite(tabla, "data/processed/tabla_estacion_dia.csv")

message(sprintf("Tabla completa: %d estaciones x %d días = %d filas.",
                uniqueN(tabla$id_estacion), length(fechas), nrow(tabla)))
