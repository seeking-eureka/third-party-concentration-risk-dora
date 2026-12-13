# Parameter loading, incident statistics and the frequency-severity simulator.
# data/parameters.csv is the single source of truth for every input.

INCIDENT_PROVIDERS <- c(
  AWS = "aws", Azure = "azure", GCP = "gcp", Equinix = "equinix",
  SWIFT = "swift", Euroclear = "euroclear", Clearstream = "clearstream",
  SAP = "sap", Salesforce = "salesforce"
)
CLOUD_CLUSTER <- c("AWS", "AZURE", "EQUINIX")
SETTLEMENT_CLUSTER <- c("SWIFT", "EUROCLEAR")
WINDOW_YEARS <- 3

# Incident data ---------------------------------------------------------------

read_incidents <- function(slug, data_dir = "data") {
  readr::read_csv(
    file.path(data_dir, paste0(slug, "_incidents.csv")),
    col_types = readr::cols(
      duration_hours = "d", region_in_scope = "l",
      source_verified = "l", include_in_calibration = "l", .default = "c"
    )
  )
}

# Inclusion rule: a partial or full outage, affecting the EU (EU region or
# facility, or a global service), traceable to an incident-specific source.
qualifies <- function(df) {
  df$severity_tier %in% c("partial_outage", "full_outage") &
    df$region_in_scope & df$source_verified
}

in_window <- function(start_ts, as_of) {
  day <- as.Date(substr(start_ts, 1, 10))
  start <- seq(as_of, length.out = 2, by = paste0("-", WINDOW_YEARS, " years"))[2]
  !is.na(day) & day >= start & day < as_of
}

incident_stats <- function(as_of, data_dir = "data") {
  purrr::imap(INCIDENT_PROVIDERS, function(slug, label) {
    df <- read_incidents(slug, data_dir)
    stopifnot(identical(df$include_in_calibration, qualifies(df)))
    listed <- in_window(df$start_ts, as_of)
    keep <- listed & df$include_in_calibration
    n <- sum(keep)
    ci <- stats::poisson.test(n, WINDOW_YEARS)$conf.int
    dur <- df$duration_hours[keep]
    tibble::tibble(
      provider = label,
      tier = if (slug %in% c("swift", "euroclear", "clearstream")) "B" else "A",
      n_listed = sum(listed), n = n, lambda = n / WINDOW_YEARS,
      lower = ci[1], upper = ci[2],
      p50 = if (n) unname(stats::quantile(dur, 0.5)) else NA_real_,
      p90 = if (n) unname(stats::quantile(dur, 0.9)) else NA_real_
    )
  }) |>
    purrr::list_rbind()
}

# Parameters ------------------------------------------------------------------

as_of_date <- function(params) {
  as.Date(as.character(params$value_numeric[params$parameter_id == "AS_OF_DATE"]), "%Y%m%d")
}

# Fills the rows that are computed from incident data (blank in the CSV).
load_parameters <- function(data_dir = "data") {
  params <- readr::read_csv(file.path(data_dir, "parameters.csv"), show_col_types = FALSE)
  stats <- incident_stats(as_of_date(params), data_dir)
  stat <- function(provider, col) stats[[col]][toupper(stats$provider) == provider]

  blank <- which(is.na(params$value_numeric))
  for (i in blank) {
    id <- params$parameter_id[i]
    provider <- sub("_.*", "", id)
    params$value_numeric[i] <- if (id == "AWS_LAMBDA") {
      (stat(provider, "n") + 0.5) / WINDOW_YEARS
    } else if (grepl("_LAMBDA$", id)) {
      stat(provider, "lambda")
    } else if (grepl("_DUR_P50$", id)) {
      stat(provider, "p50")
    } else if (grepl("_DUR_P90$", id)) {
      stat(provider, "p90")
    } else {
      NA_real_
    }
  }
  stopifnot("unfilled parameter" = !anyNA(params$value_numeric))
  params
}

param_vector <- function(params) stats::setNames(params$value_numeric, params$parameter_id)

# A *_OVERRIDE row replaces a value the data cannot support.
par_get <- function(p, id) {
  value <- if (paste0(id, "_OVERRIDE") %in% names(p)) p[[paste0(id, "_OVERRIDE")]] else p[id]
  if (length(value) != 1 || is.na(value)) stop("missing parameter: ", id)
  unname(value)
}

override_id <- function(p, id) {
  if (paste0(id, "_OVERRIDE") %in% names(p)) paste0(id, "_OVERRIDE") else id
}

bil_rate <- function(p) {
  unname(p[["FIRM_AUM_EUR"]] * p[["BLENDED_FEE_BPS"]] / 1e4 / p[["HOURS_PER_YEAR"]])
}

lognormal_params <- function(p, prefix) {
  mu <- log(par_get(p, paste0(prefix, "_DUR_P50")))
  sigma_id <- paste0(prefix, "_DUR_SIGMA")
  sg <- if (sigma_id %in% names(p)) {
    p[[sigma_id]]
  } else {
    (log(par_get(p, paste0(prefix, "_DUR_P90"))) - mu) / stats::qnorm(0.9)
  }
  list(mu = mu, sg = max(sg, p[["SIGMA_FLOOR"]]))
}

# Building blocks -------------------------------------------------------------

# Delegated Regulation (EU) 2024/1772, Art. 8: critical services affected and at
# least two materiality thresholds met. Data-loss, reputational and recurring-
# incident routes are not modeled.
classify_major <- function(cif, duration_h, economic_eur, clients_met, geo_met, p) {
  downtime_met <- duration_h > p[["DOWNTIME_THRESHOLD_H"]] |
    duration_h > p[["DURATION_THRESHOLD_H"]]
  met <- downtime_met + (economic_eur > p[["ECON_THRESHOLD_EUR"]]) + clients_met + geo_met
  cif & met >= 2
}

# Share of an outage that falls inside the business-day settlement window.
# start_h is measured from Monday 00:00.
window_share <- function(start_h, duration_h, open = 9, close = 17.5) {
  cumulative <- function(t) {
    rest <- t %% 168
    total <- (t %/% 168) * 5 * (close - open)
    for (day in 0:4) total <- total + pmin(pmax(rest - (24 * day + open), 0), close - open)
    total
  }
  (cumulative(start_h + duration_h) - cumulative(start_h)) / duration_h
}

# Common random numbers: every (process, variable, event slot) has its own fixed
# stream, so scenarios differ only through their parameters.
PROCESSES <- c(
  "AWS", "AZURE", "EQUINIX", "Bloomberg", "SWIFT", "EUROCLEAR",
  "TradeSaaS", "RegReportSaaS", "SHOCK"
)
VARIABLES <- c(
  "freq", "dur", "start", "client", "geo", "reg",
  "hit_AWS", "hit_AZURE", "hit_EQUINIX"
)
stream_cache <- new.env(parent = emptyenv())

stream <- function(process, variable, slot, n, seed) {
  key <- paste(process, variable, slot, n, seed)
  if (is.null(stream_cache[[key]])) {
    set.seed(seed + 100000 * match(process, PROCESSES) +
      1000 * match(variable, VARIABLES) + slot)
    stream_cache[[key]] <- stats::runif(n)
  }
  stream_cache[[key]]
}

# Latent normals with equal pairwise correlation theta, one column per member.
correlated_uniforms <- function(members, theta, n, seed) {
  z <- sapply(members, \(m) stats::qnorm(stream(m, "freq", 0, n, seed)))
  sigma <- matrix(theta, length(members), length(members))
  diag(sigma) <- 1
  u <- stats::pnorm(z %*% chol(sigma))
  colnames(u) <- members
  u
}

# Network ---------------------------------------------------------------------

# Which first-tier services each provider outage takes down.
build_network <- function(edges, register_naive = FALSE) {
  first <- edges[edges$from_node == "FIRM", ]
  sub <- edges[edges$edge_type == "sub_outsourced", ]
  providers <- c("AWS", "AZURE", "EQUINIX", "Bloomberg", "SWIFT", "EUROCLEAR")
  impact <- lapply(stats::setNames(nm = providers), function(x) {
    via <- if (register_naive) character(0) else sub$from_node[sub$to_node == x]
    intersect(c(x, via), first$to_node)
  })
  hosts <- stats::setNames(providers, providers)
  if (register_naive) {
    for (i in seq_len(nrow(sub))) {
      impact[[sub$from_node[i]]] <- sub$from_node[i]
      hosts[[sub$from_node[i]]] <- sub$to_node[i]
    }
  }
  list(
    impact = impact, hosts = hosts,
    cif = stats::setNames(first$criticality == "CIF", first$to_node),
    weight = stats::setNames(first$service_weight, first$to_node)
  )
}

# Share of firm revenue lost per hour when this set of services is down. The
# default charges the firm's revenue once: the largest single weight.
exposure <- function(services, net, p, revenue_rule) {
  if (length(services) == 0) return(0)
  if (revenue_rule == "weights") return(min(1, sum(net$weight[services])))
  max(ifelse(net$cif[services], p[["CIF_WEIGHT"]], p[["NONCIF_WEIGHT"]]))
}

# Simulation ------------------------------------------------------------------

simulate <- function(p, edges, register_naive = FALSE, common_shock = FALSE,
                     revenue_rule = c("max", "weights")) {
  revenue_rule <- match.arg(revenue_rule)
  stopifnot(!(register_naive && common_shock))
  n <- as.integer(p[["MC_TRIALS"]])
  seed <- as.integer(p[["MC_SEED"]])
  net <- build_network(edges, register_naive)
  rate <- bil_rate(p)
  reg_mu <- log(p[["REGULATORY_COST_P50"]])
  reg_sg <- (log(p[["REGULATORY_COST_P90"]]) - reg_mu) / stats::qnorm(0.9)

  processes <- names(net$impact)
  lambda <- sapply(processes, function(x) {
    host <- net$hosts[[x]]
    base <- par_get(p, paste0(toupper(host), "_LAMBDA"))
    if (x != host) base * p[["NAIVE_VENDOR_LAMBDA_MULT"]] else base
  })
  # The shock replaces part of each member's own rate, so marginal rates hold.
  if (common_shock) {
    for (m in CLOUD_CLUSTER) {
      lambda[m] <- max(0, lambda[m] -
        p[["REGIONAL_SHOCK_LAMBDA"]] * p[[paste0("REGIONAL_SHOCK_P_", m)]])
    }
  }

  u <- cbind(
    correlated_uniforms(CLOUD_CLUSTER, p[["COPULA_THETA"]], n, seed),
    correlated_uniforms(SETTLEMENT_CLUSTER, p[["COPULA_THETA_SETTLEMENT"]], n, seed)
  )
  counts <- sapply(processes, function(x) {
    ux <- if (x %in% colnames(u)) u[, x] else stream(x, "freq", 0, n, seed)
    stats::qpois(ux, lambda[[x]])
  })

  labels <- c(processes, if (common_shock) "SHOCK")
  bil <- matrix(0, n, length(labels), dimnames = list(NULL, labels))
  reg <- bil
  events <- major_events <- 0

  add_events <- function(label, slot, idx, duration, share_rev, cif, p_geo) {
    share <- window_share(
      stream(label, "start", slot, n, seed)[idx] * 168, duration,
      p[["WINDOW_START_H"]], p[["WINDOW_END_H"]]
    )
    loss <- rate * duration * (1 + (p[["SETTLEMENT_MULT"]] - 1) * share) * share_rev
    major <- classify_major(
      cif, duration, loss + p[["RESPONSE_FIXED_COST"]],
      stream(label, "client", slot, n, seed)[idx] < p[["P_CLIENT_THRESHOLD"]],
      stream(label, "geo", slot, n, seed)[idx] < p_geo, p
    )
    cost <- ifelse(major, stats::qlnorm(stream(label, "reg", slot, n, seed)[idx], reg_mu, reg_sg), 0)
    bil[idx, label] <<- bil[idx, label] + loss
    reg[idx, label] <<- reg[idx, label] + cost
    events <<- events + length(idx)
    major_events <<- major_events + sum(major)
  }

  for (x in processes) {
    services <- net$impact[[x]]
    host <- net$hosts[[x]]
    dp <- lognormal_params(p, toupper(host))
    share_rev <- exposure(services, net, p, revenue_rule)
    cif <- any(net$cif[services])
    p_geo <- if (x %in% SETTLEMENT_CLUSTER) p[["P_GEO_SPREAD_FMI"]] else p[["P_GEO_SPREAD"]]
    for (k in seq_len(max(counts[, x]))) {
      idx <- which(counts[, x] >= k)
      duration <- pmax(0.1, stats::qlnorm(stream(x, "dur", k, n, seed)[idx], dp$mu, dp$sg))
      add_events(x, k, idx, duration, share_rev, cif, p_geo)
    }
  }

  if (common_shock) {
    shocks <- stats::qpois(stream("SHOCK", "freq", 0, n, seed), p[["REGIONAL_SHOCK_LAMBDA"]])
    dp <- lognormal_params(p, "REGIONAL_SHOCK")
    # One row per subset of members a shock can hit
    subsets <- as.matrix(expand.grid(rep(list(c(FALSE, TRUE)), length(CLOUD_CLUSTER))))
    services <- lapply(seq_len(nrow(subsets)), \(i) unique(unlist(net$impact[CLOUD_CLUSTER[subsets[i, ]]])))
    share_by <- sapply(services, exposure, net = net, p = p, revenue_rule = revenue_rule)
    cif_by <- sapply(services, \(s) any(net$cif[s]))
    for (k in seq_len(max(shocks))) {
      idx <- which(shocks >= k)
      hit <- sapply(CLOUD_CLUSTER, \(m) stream("SHOCK", paste0("hit_", m), k, n, seed)[idx] <
        p[[paste0("REGIONAL_SHOCK_P_", m)]])
      hit <- matrix(hit, nrow = length(idx))
      code <- as.vector(1 + hit %*% 2^(seq_along(CLOUD_CLUSTER) - 1))
      some <- code > 1
      duration <- pmax(0.1, stats::qlnorm(stream("SHOCK", "dur", k, n, seed)[idx], dp$mu, dp$sg)) *
        ifelse(rowSums(hit) >= 2, p[["SIMULTANEITY_DUR_MULT"]], 1)
      add_events("SHOCK", k, idx[some], duration[some], share_by[code[some]],
        cif_by[code[some]], p[["P_GEO_SPREAD"]])
    }
  }

  loss <- bil + reg
  list(
    total = rowSums(loss), bil = rowSums(bil), reg = rowSums(reg), by_process = loss,
    events_per_year = events / n, major_per_year = major_events / n
  )
}

# Summaries -------------------------------------------------------------------

var_q <- function(x, level) unname(stats::quantile(x, level))

risk_summary <- function(total) {
  c(mean = mean(total), var95 = var_q(total, 0.95), var99 = var_q(total, 0.99))
}

# Euler allocation: expected loss of each process in the years at or beyond
# VaR. The contributions add up to the tail mean (TVaR).
tail_contributions <- function(result, level = 0.99) {
  tail <- result$total >= var_q(result$total, level)
  colMeans(result$by_process[tail, , drop = FALSE])
}

# Correlation of annual incident counts implied by a latent correlation.
induced_count_correlation <- function(theta, lambda_a, lambda_b, p) {
  u <- correlated_uniforms(c("AWS", "AZURE"), theta, as.integer(p[["MC_TRIALS"]]),
    as.integer(p[["MC_SEED"]]))
  stats::cor(stats::qpois(u[, 1], lambda_a), stats::qpois(u[, 2], lambda_b))
}

# One-at-a-time swing in VaR 99 for every parameter with a documented range.
tornado <- function(params, edges) {
  p <- param_vector(params)
  ranged <- params[!is.na(params$low) & !is.na(params$high), ]
  purrr::pmap(ranged[c("parameter_id", "low", "high")], function(parameter_id, low, high) {
    run <- function(value) {
      q <- p
      q[[parameter_id]] <- value
      var_q(simulate(q, edges)$total, 0.99)
    }
    tibble::tibble(parameter_id, low, high, var99_low = run(low), var99_high = run(high))
  }) |>
    purrr::list_rbind() |>
    dplyr::mutate(swing = abs(var99_high - var99_low)) |>
    dplyr::arrange(dplyr::desc(swing))
}
