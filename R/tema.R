# Estilo gráfico común a todos los notebooks.
# Base: el estilo de los gráficos de bayesAB (theme_minimal, ejes en negrita,
# rellenos semitransparentes con borde). Colores: los de la presentación del grupo
# (violeta y coral), completados con una paleta que combina con el coral.

library(ggplot2)

col_violeta <- "#5E4FA2"
col_coral   <- "#E07A5F"
col_salvia  <- "#81B29A"
col_arena   <- "#F2CC8F"
col_pizarra <- "#3D405B"
col_gris    <- "grey65"

# Un color fijo por modelo, para que se reconozcan en todos los gráficos
col_modelos <- c(
  "GLM Poisson"   = col_arena,
  "GLM Bin. Neg." = col_salvia,
  "GAMLSS NBI"    = col_coral,
  "NGBoost NB"    = col_violeta
)

tema_tp <- function(base = 13) {
  theme_minimal(base_size = base) +
    theme(
      axis.text        = element_text(face = "bold", colour = "grey30"),
      plot.title       = element_text(size = base + 3),
      plot.subtitle    = element_text(colour = "grey35"),
      legend.title     = element_blank(),
      strip.text       = element_text(face = "bold", size = base),
      panel.grid.minor = element_blank()
    )
}
theme_set(tema_tp())

# Colores por defecto: violeta, coral y después el resto de la paleta
options(
  ggplot2.discrete.colour = c(col_violeta, col_coral, col_salvia, col_arena, col_pizarra),
  ggplot2.discrete.fill   = c(col_violeta, col_coral, col_salvia, col_arena, col_pizarra)
)
