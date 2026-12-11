# =============================================================================
# 01_descarga.R
# Descarga los datos crudos que usa el trabajo:
#   1. Viajes de EcoBici 2024 y 2025 (portal de datos abiertos de la Ciudad)
#   2. Clima diario de CABA (Open-Meteo, archivo histórico)
#   3. Feriados nacionales (API pública argentinadatos.com)
# Se corre una sola vez. Los archivos quedan en data/raw/ (fuera de git).
# =============================================================================

library(jsonlite)

dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)
options(timeout = 3600)  # los ZIP pesan ~200 MB cada uno

anios <- c(2024, 2025)

# --- 1. Viajes de EcoBici -----------------------------------------------------
# Fuente: https://data.buenosaires.gob.ar/dataset/bicicletas-publicas
url_base <- paste0("https://cdn.buenosaires.gob.ar/datosabiertos/datasets/",
                   "transporte-y-obras-publicas/bicicletas-publicas/")

for (anio in anios) {
  destino <- sprintf("data/raw/recorridos-realizados-%d.zip", anio)
  if (!file.exists(destino)) {
    download.file(paste0(url_base, basename(destino)), destino, mode = "wb")
  }
}

# --- 2. Clima diario ----------------------------------------------------------
# Fuente: https://open-meteo.com/en/docs/historical-weather-api
# Un único punto para toda la Ciudad (centro aproximado de CABA).
url_clima <- paste0(
  "https://archive-api.open-meteo.com/v1/archive",
  "?latitude=-34.61&longitude=-58.38",
  "&start_date=", min(anios), "-01-01&end_date=", max(anios), "-12-31",
  "&daily=temperature_2m_max,temperature_2m_min,precipitation_sum,wind_speed_10m_max",
  "&timezone=America%2FArgentina%2FBuenos_Aires"
)
clima <- fromJSON(url_clima)$daily
clima <- data.frame(
  fecha       = as.Date(clima$time),
  temp_max    = clima$temperature_2m_max,
  temp_min    = clima$temperature_2m_min,
  precip_mm   = clima$precipitation_sum,
  viento_max  = clima$wind_speed_10m_max
)
write.csv(clima, "data/raw/clima_caba.csv", row.names = FALSE)

# --- 3. Feriados nacionales -----------------------------------------------------
# Fuente: https://api.argentinadatos.com (incluye feriados puente)
feriados <- do.call(rbind, lapply(anios, function(anio) {
  fromJSON(sprintf("https://api.argentinadatos.com/v1/feriados/%d", anio))
}))
write.csv(feriados, "data/raw/feriados.csv", row.names = FALSE)

message("Descarga completa: ", paste(list.files("data/raw"), collapse = ", "))
