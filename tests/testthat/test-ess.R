# Layer 5: ESS is accurate.
# An AR(1) chain x_t = phi * x_(t-1) + e_t has a known ESS,
# n (1 - phi) / (1 + phi). summarise_chain's ESS must match it, and agree with
# coda::effectiveSize().
#
# Calibration (native R 4.5.2, 30 seeds, Dec 13): the ESS is unbiased (mean
# 0.99 of the truth for every phi) but noisy, with sd 0.02, 0.05 and 0.09 of
# the truth at phi = 0, 0.5 and 0.9. A single chain at phi = 0.9 lands outside
# 15% for about 1 seed in 10 (seed 1 is one of them: 19%). So the comparison
# with the truth averages over seeds 1 to 20: that average has sd of at most
# 0.09 / sqrt(20) = 0.02, and must be within 5% (more than 2 sd, and tight
# enough to catch a real bias). The comparison with coda uses one chain
# (seed 1) and the SPEC.md tolerance of 15%.

ar1_chain <- function(phi, n, seed) {
  set.seed(seed)
  innovations <- rnorm(n)
  innovations[1] <- innovations[1] / sqrt(1 - phi^2)   # start in the stationary distribution
  as.numeric(stats::filter(innovations, phi, method = "recursive"))
}

n <- 20000

for (phi in c(0, 0.5, 0.9)) {
  true_ess <- n * (1 - phi) / (1 + phi)

  test_that(sprintf("phi = %.1f: ESS averaged over 20 AR(1) chains is within 5%% of the truth", phi), {
    ratios <- vapply(1:20, function(seed) summarise_chain(ar1_chain(phi, n, seed))$ess / true_ess,
                     numeric(1))
    expect_lt(abs(mean(ratios) - 1), 0.05)
  })

  test_that(sprintf("phi = %.1f: ESS is within 15%% of coda::effectiveSize()", phi), {
    chain <- ar1_chain(phi, n, seed = 1)
    ratio <- summarise_chain(chain)$ess / unname(coda::effectiveSize(chain))
    expect_lt(abs(ratio - 1), 0.15)
  })
}

test_that("a more autocorrelated chain has a lower ESS", {
  ess <- vapply(c(0, 0.5, 0.9), function(phi) summarise_chain(ar1_chain(phi, n, 1))$ess,
                numeric(1))
  expect_true(all(diff(ess) < 0))
})
