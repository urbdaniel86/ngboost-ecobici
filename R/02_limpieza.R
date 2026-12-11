# =============================================================================
# 02_limpieza.R
# Lee los viajes de EcoBici 2024 y 2025, unifica los formatos de ambos años,
# aplica las reglas de limpieza y cuenta los viajes por estación de origen y día.
#
# Salidas (data/processed/):
#   - viajes_estacion_dia.csv : id_estacion, fecha, n_viajes (solo días con viajes)
#   - estaciones.csv          : un registro por estación con nombre y coordenadas
# y output/limpieza_resumen.csv con cuántos viajes saca cada regla.
#
# Diferencias entre años que este script resuelve (vistas en la inspección):
#   - 2025 agrega el sufijo "BAEcobici" a los ids y trae la duración como texto
#     con separador de miles ("1,234"). En 2024 son enteros.
#   - El id de estación es el mismo en ambos años (sin el sufijo). El número que
#     aparece en el nombre ("023 - ALMAGRO") NO sirve para unir: hay números
#     públicos repetidos y estaciones renumeradas.
#   - Las fechas vienen en hora local de Buenos Aires aunque se lean como UTC:
#     el día se toma tal cual, sin convertir zona horaria.
#   - 2025 ya no incluye viajes de menos de 60 segundos; a 2024 se le aplica el
#     mismo corte para que los dos años sean comparables.
# =============================================================================

library(data.table)

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
dir.create("output", showWarnings = FALSE)

leer_viajes <- function(anio) {
  zip <- sprintf("data/raw/recorridos-realizados-%d.zip", anio)
  csv <- unzip(zip, exdir = tempdir())
  d <- fread(csv, encoding = "UTF-8", showProgress = FALSE)
  unlink(csv)
  setnames(d, tolower(names(d)))               # "Id_recorrido" -> "id_recorrido"
  d[, .(
    anio        = anio,
    id_recorrido = as.character(id_recorrido),
    duracion_s  = as.integer(gsub(",", "", as.character(duracion_recorrido))),
    fecha       = as.IDate(fecha_origen_recorrido),       # día local, sin conversión
    id_estacion = as.integer(sub("BAEcobici", "", as.character(id_estacion_origen))),
    nombre      = trimws(nombre_estacion_origen),
    lat         = as.numeric(lat_estacion_origen),
    lon         = as.numeric(long_estacion_origen)
  )]
}

viajes <- rbindlist(lapply(c(2024, 2025), leer_viajes))

# --- Reglas de limpieza, aplicadas en orden y registradas -----------------------
resumen <- data.table(paso = "viajes leídos", viajes = nrow(viajes))
registrar <- function(paso) {
  resumen <<- rbind(resumen, data.table(paso = paso, viajes = nrow(viajes)))
}

viajes <- viajes[!duplicated(id_recorrido)]
registrar("sin id de viaje duplicado")

viajes <- viajes[!is.na(id_estacion) & !is.na(fecha)]
registrar("con estación y fecha de origen")

viajes <- viajes[year(fecha) == anio]          # quita viajes del año anterior
registrar("fecha dentro del año del archivo")

viajes <- viajes[duracion_s >= 60]
registrar("duración de al menos 60 segundos")

viajes <- viajes[duracion_s <= 24 * 3600]
registrar("duración de hasta 24 horas")

resumen[, sacados := shift(viajes) - viajes]
print(resumen)
fwrite(resumen, "output/limpieza_resumen.csv")

# --- Tabla de estaciones --------------------------------------------------------
# Nombre más frecuente y coordenadas medianas (algunas estaciones se movieron
# unos metros dentro del año).
estaciones <- viajes[!is.na(lat), .(
  nombre      = names(which.max(table(nombre))),
  lat         = median(lat),
  lon         = median(lon),
  viajes_2024 = sum(anio == 2024),
  viajes_2025 = sum(anio == 2025)
), by = id_estacion]
setorder(estaciones, id_estacion)
fwrite(estaciones, "data/processed/estaciones.csv")

# --- Conteo por estación y día --------------------------------------------------
conteos <- viajes[, .(n_viajes = .N), by = .(id_estacion, fecha)]
setorder(conteos, id_estacion, fecha)
fwrite(conteos, "data/processed/viajes_estacion_dia.csv")

message(sprintf("Listo: %d estaciones, %d filas estación-día con viajes.",
                nrow(estaciones), nrow(conteos)))
