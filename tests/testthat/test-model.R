root <- testthat::test_path("..", "..")
source(file.path(root, "R", "model.R"))
data_dir <- file.path(root, "data")
params <- load_parameters(data_dir)
p <- param_vector(params)
p[["MC_TRIALS"]] <- 20000
edges <- readr::read_csv(file.path(data_dir, "dependency_graph.csv"), show_col_types = FALSE)

test_that("each provider takes down the expected first-tier services", {
  impact <- build_network(edges)$impact
  expect_setequal(impact$AWS, c("AWS", "TradeSaaS"))
  expect_setequal(impact$AZURE, c("AZURE", "RegReportSaaS"))
  for (x in c("EQUINIX", "Bloomberg", "SWIFT", "EUROCLEAR")) expect_equal(impact[[x]], x)
  naive <- build_network(edges, register_naive = TRUE)$impact
  expect_equal(naive$AWS, "AWS")
  expect_equal(naive$TradeSaaS, "TradeSaaS")
})

test_that("revenue is charged once per incident", {
  net <- build_network(edges)
  expect_equal(exposure(c("AWS", "TradeSaaS"), net, p, "max"), 1)
  expect_equal(exposure("RegReportSaaS", net, p, "max"), 0.25)
  expect_lte(exposure(names(net$weight), net, p, "weights"), 1)

  q <- p
  q[["SETTLEMENT_MULT"]] <- 1
  q[c("AZURE_LAMBDA_OVERRIDE", "EQUINIX_LAMBDA_OVERRIDE", "BLOOMBERG_LAMBDA",
      "SWIFT_LAMBDA", "EUROCLEAR_LAMBDA")] <- 0
  res <- simulate(q, edges)
  dp <- lognormal_params(q, "AWS")
  hit <- res$by_process[, "AWS"] > 0
  one <- which(hit & stats::qpois(correlated_uniforms(CLOUD_CLUSTER, q[["COPULA_THETA"]],
    20000, 42)[, "AWS"], q[["AWS_LAMBDA"]]) == 1)
  duration <- pmax(0.1, stats::qlnorm(stream("AWS", "dur", 1, 20000, 42)[one], dp$mu, dp$sg))
  expect_equal(res$bil[one], bil_rate(q) * duration)
})

test_that("revenue rate is AUM x fee / hours", {
  expect_equal(bil_rate(p), 35e9 * 0.00375 / 8760)
})

test_that("major-incident classification follows the two-threshold rule", {
  check <- function(cif, h, eur, clients, geo) classify_major(cif, h, eur, clients, geo, p)
  expect_false(check(TRUE, 3, 50000, FALSE, FALSE)) # downtime only
  expect_true(check(TRUE, 3, 150000, FALSE, FALSE)) # downtime + economic
  expect_true(check(TRUE, 1, 150000, TRUE, FALSE)) # economic + clients
  expect_false(check(TRUE, 1, 150000, FALSE, FALSE)) # economic only
  expect_true(check(TRUE, 3, 0, FALSE, TRUE)) # downtime + geography
  expect_false(check(FALSE, 30, 500000, TRUE, TRUE)) # no critical service
  expect_false(check(TRUE, 2, 150000, FALSE, FALSE)) # exactly 2 h is not over 2 h
})

test_that("settlement window share is measured over business hours", {
  expect_equal(window_share(9, 8.5), 1) # Monday 09:00 to 17:30
  expect_equal(window_share(24 * 5 + 9, 8.5), 0) # Saturday
  expect_equal(window_share(0, 168), 5 * 8.5 / 168)
  expect_equal(window_share(17, 1), 0.5)
})

test_that("a process that never fires contributes exactly nothing", {
  q <- p
  q[["BLOOMBERG_LAMBDA"]] <- 0
  with_b <- simulate(p, edges)
  without <- simulate(q, edges)
  expect_equal(without$total, with_b$total - with_b$by_process[, "Bloomberg"])
})

test_that("tail contributions add up to TVaR", {
  res <- simulate(p, edges)
  tail <- res$total[res$total >= var_q(res$total, 0.99)]
  expect_equal(sum(tail_contributions(res)), mean(tail))
})

test_that("empirical parameters agree with the incident files", {
  raw <- readr::read_csv(file.path(data_dir, "parameters.csv"), show_col_types = FALSE)
  expect_true(all(is.na(raw$value_numeric[raw$data_tier %in% c("empirical", "derived")])))
  stats <- incident_stats(as_of_date(params), data_dir)
  get <- function(x) stats[toupper(stats$provider) == x, ]
  expect_equal(p[["SWIFT_LAMBDA"]], get("SWIFT")$n / 3)
  expect_equal(p[["EUROCLEAR_LAMBDA"]], get("EUROCLEAR")$n / 3)
  expect_equal(p[["EUROCLEAR_DUR_P50"]], get("EUROCLEAR")$p50)
  expect_equal(p[["AWS_LAMBDA"]], (get("AWS")$n + 0.5) / 3)
})

test_that("exact Poisson interval for three events in three years", {
  ci <- stats::poisson.test(3, 3)$conf.int
  expect_equal(round(ci[1:2], 3), c(0.206, 2.922))
})

test_that("designation flags match the official list", {
  nodes <- readr::read_csv(file.path(data_dir, "node_attributes.csv"), show_col_types = FALSE)
  expect_setequal(nodes$name[nodes$ctpp_designated], c("AWS", "AZURE", "EQUINIX", "Bloomberg"))
})
