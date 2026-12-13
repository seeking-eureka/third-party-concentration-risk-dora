# Shared setup sourced by every page: packages, plot theme, data and helpers.
library(kableExtra)   # Table formatting
library(knitr)        # Document rendering
library(scales)       # Axis and label formatting
library(tidyverse)    # Data manipulation and ggplot2
library(igraph)       # Dependency network
library(tidygraph)    # Tidy interface to igraph
library(ggraph)       # Network visualization

source("R/model.R")

# ---------------------------------------------------------------------------
# Brand colors
# ---------------------------------------------------------------------------
brand_primary   <- "#1A1A2E"
brand_secondary <- "#16213E"
brand_accent    <- "#0F3460"
brand_highlight <- "#E94560"
brand_surface   <- "#F5F5F5"
brand_text      <- "#1A1A2E"

brand_palette <- c(
  primary   = brand_primary,
  secondary = brand_secondary,
  accent    = brand_accent,
  highlight = brand_highlight
)

# ---------------------------------------------------------------------------
# ggplot2 theme
# ---------------------------------------------------------------------------
brand_font <- if ("Roboto" %in% systemfonts::system_fonts()$family) "Roboto" else "sans"

theme_brand <- function(base_size = 12) {
  theme_minimal(base_size = base_size) +
    theme(
      text             = element_text(family = brand_font, color = brand_text),
      plot.title       = element_text(size = base_size + 2, face = "bold",
                                      color = brand_primary, margin = margin(b = 8)),
      plot.subtitle    = element_text(size = base_size, color = brand_secondary,
                                      margin = margin(b = 12)),
      plot.caption     = element_text(size = base_size - 2, color = "#6E6E73",
                                      hjust = 0, margin = margin(t = 10)),
      axis.title       = element_text(size = base_size - 1, color = brand_secondary),
      axis.text        = element_text(size = base_size - 2, color = brand_text),
      panel.grid.major = element_line(color = "#E5E5E5", linewidth = 0.4),
      panel.grid.minor = element_blank(),
      legend.position  = "bottom",
      legend.title     = element_text(size = base_size - 1, face = "bold"),
      legend.text      = element_text(size = base_size - 2),
      strip.text       = element_text(size = base_size - 1, face = "bold",
                                      color = brand_primary),
      plot.background  = element_rect(fill = "#FEFEFA", color = NA),
      panel.background = element_rect(fill = "#FEFEFA", color = NA)
    )
}

theme_set(theme_brand())

g <- readRDS("data/graph.rds")
edges <- read_csv("data/dependency_graph.csv", show_col_types = FALSE)
failure_domains <- read_csv("data/failure_domains.csv", show_col_types = FALSE)

params <- load_parameters()
p <- param_vector(params)
stats <- incident_stats(as_of_date(params))

house_table <- function(x, ...) {
  kable(x, format = "html", ...) |>
    kable_styling(bootstrap_options = c("striped", "hover", "condensed"),
      full_width = TRUE, position = "left", font_size = 13)
}
eur_m <- function(x) sprintf("€%.2fM", x / 1e6)
eur <- function(x) paste0("€", comma(x, accuracy = 1))
pct <- function(x) percent(x, accuracy = 1)
signed_m <- function(x) if (abs(x) < 5000) "under €0.01M" else paste0(if (x < 0) "−" else "+", eur_m(abs(x)))
direction <- function(x, up = "higher", down = "lower") if (x >= 0) up else down
