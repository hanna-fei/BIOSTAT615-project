# Layer 1: targets are right up to a constant.
# For every row of a Run, log_r must equal log(true density at the proposal)
# minus log(true density at the current position), wherever the proposal is
# inside the support. Any constant left out of the target cancels in r, so this
# checks each preset's target without needing its normalizing constant.

log_bimodal_density <- function(x) {
  log(0.3 * dnorm(x, -3, 1) + 0.7 * dnorm(x, 3, 1))
}

expect_log_r_matches <- function(run, log_density) {
  inside <- is.finite(run$log_r)
  expected <- log_density(run$proposal[inside]) - log_density(run$current[inside])
  expect_equal(run$log_r[inside], expected, tolerance = 1e-8)
}

test_that("the Drug trial target is Beta(k + 1, n - k + 1) up to a constant", {
  for (data in list(c(k = 14, n = 20), c(k = 0, n = 5), c(k = 9, n = 9))) {
    k <- data[["k"]]
    n <- data[["n"]]
    run <- run_chain("Drug trial", k = k, n = n, step_size = 0.3,
                     start = 0.5, iterations = 400, seed = 11)
    # Enough in-support proposals for the check to mean something.
    expect_gt(sum(is.finite(run$log_r)), 100)
    expect_log_r_matches(run, function(p) dbeta(p, k + 1, n - k + 1, log = TRUE))
  }
})

test_that("the Standard normal target is N(0, 1) up to a constant", {
  run <- run_chain("Standard normal", step_size = 2.4, start = 0,
                   iterations = 400, seed = 12)
  expect_true(all(is.finite(run$log_r)))
  expect_log_r_matches(run, function(x) dnorm(x, log = TRUE))
})

test_that("the Bimodal target is the 30/70 Normal mixture up to a constant", {
  # Step size 4 crosses between the modes, so both mixture components are hit.
  run <- run_chain("Bimodal distribution", step_size = 4, start = -3,
                   iterations = 400, seed = 13)
  expect_true(all(is.finite(run$log_r)))
  expect_true(any(run$position < 0) && any(run$position > 0))
  expect_log_r_matches(run, log_bimodal_density)
})

test_that("the Bimodal target stays finite far from both modes", {
  # At x = 60 the density is about exp(-1600), which underflows to 0 in double
  # precision (log(0.3 * dnorm(60, -3) + 0.7 * dnorm(60, 3)) is -Inf). Computed
  # stably, log f is still finite, so this starting point is accepted.
  expect_equal(log_bimodal_density(60), -Inf)
  expect_no_error(
    run <- run_chain("Bimodal distribution", step_size = 1, start = 60,
                     iterations = 50, seed = 14)
  )
  expect_true(all(is.finite(run$log_r)))
})
