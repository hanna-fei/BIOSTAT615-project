# Layer 4: the sampler converges, and fails when it should.
# At a well-tuned step size, a 20,000-iteration Run with 10% burn-in recovers
# each preset's true mean and quartiles. On the Bimodal distribution, a small
# step size started in the left mode stays there and gets the mean wrong.
#
# Tolerances are about 4 times the spread over 30 seeds (seeds 1 to 30),
# measured in native R 4.5.2 with this run_chain (Dec 13):
#
#   Preset                Step  sd: mean    Q1      Q2      Q3     -> tolerance: mean   Q1     Q2     Q3
#   Drug trial            0.25      0.0015  0.0019  0.0022  0.0020                0.01   0.008  0.009  0.008
#   Standard normal       2.4       0.0141  0.0186  0.0182  0.0193                0.06   0.08   0.08   0.08
#   Bimodal distribution  4         0.0600  0.1172  0.0449  0.0219                0.25   0.47   0.18   0.09
#
# The mean tolerances are the ones in SPEC.md (planning measured the same
# spreads). Bimodal Q1 is wide because it sits in the small mode, and how much
# mass a Run puts there varies. Each test uses seed 1, the first seed tried.

# The Bimodal distribution's quartiles, from its exact CDF.
bimodal_quantile <- function(p) {
  cdf <- function(x) 0.3 * pnorm(x, -3) + 0.7 * pnorm(x, 3)
  uniroot(function(x) cdf(x) - p, c(-10, 10), tol = 1e-12)$root
}

convergence_cases <- list(
  list(preset = "Drug trial", k = 14, n = 20, step_size = 0.25, start = 0.5,
       true_mean = 15 / 22, true_quartiles = qbeta(c(0.25, 0.5, 0.75), 15, 7),
       mean_tolerance = 0.01, quartile_tolerance = c(0.008, 0.009, 0.008)),
  list(preset = "Standard normal", k = NULL, n = NULL, step_size = 2.4, start = 0,
       true_mean = 0, true_quartiles = qnorm(c(0.25, 0.5, 0.75)),
       mean_tolerance = 0.06, quartile_tolerance = c(0.08, 0.08, 0.08)),
  list(preset = "Bimodal distribution", k = NULL, n = NULL, step_size = 4, start = -3,
       true_mean = 1.2, true_quartiles = vapply(c(0.25, 0.5, 0.75), bimodal_quantile, numeric(1)),
       mean_tolerance = 0.25, quartile_tolerance = c(0.47, 0.18, 0.09))
)

for (case in convergence_cases) {
  test_that(paste0(case$preset, ": a well-tuned Run recovers the true mean and quartiles"), {
    run <- run_chain(case$preset, k = case$k, n = case$n, step_size = case$step_size,
                     start = case$start, iterations = 20000, seed = 1)
    summary <- summarise_chain(run$position, burn_in = 2000)
    kept <- run$position[2001:20000]

    expect_lt(abs(summary$estimate - case$true_mean), case$mean_tolerance)
    quartiles <- quantile(kept, c(0.25, 0.5, 0.75), names = FALSE)
    for (q in 1:3) {
      expect_lt(abs(quartiles[q] - case$true_quartiles[q]), case$quartile_tolerance[q],
                label = paste0("|Q", q, " - true Q", q, "|"))
    }
  })
}

test_that("Drug trial with k = 14 and n = 20 estimates 15/22", {
  run <- run_chain("Drug trial", k = 14, n = 20, step_size = 0.25, start = 0.5,
                   iterations = 20000, seed = 1)
  expect_equal(get_target("Drug trial", 14, 20)$true_mean, 15 / 22)
  expect_lt(abs(summarise_chain(run$position, burn_in = 2000)$estimate - 15 / 22), 0.01)
})

test_that("Bimodal with a small step size gets stuck in the left mode and is wrong", {
  # Step size 0.05 from -3 almost never crosses the low-density gap at 0, so
  # the estimate stays negative, far from the true mean +1.2.
  run <- run_chain("Bimodal distribution", step_size = 0.05, start = -3,
                   iterations = 20000, seed = 1)
  estimate <- summarise_chain(run$position, burn_in = 2000)$estimate
  expect_lt(estimate, 0)
  expect_gt(abs(estimate - 1.2), 1)
  expect_true(all(run$position < 0))
})
