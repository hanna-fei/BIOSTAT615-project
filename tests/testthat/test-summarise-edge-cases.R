# summarise_chain(): its contract and edge cases.
# (ESS accuracy against AR(1) chains and coda is test layer 5, in test-ess.R.)

set.seed(615)  # for the hand-made random-walk chains below

test_that("summarise_chain returns the documented diagnostics", {
  run <- run_chain("Standard normal", step_size = 2.4, start = 0,
                   iterations = 2000, seed = 21)
  summary <- summarise_chain(run$position, burn_in = 200, upto = 2000)

  expect_named(summary, c("acceptance_rate", "kept", "estimate", "acf",
                          "ess", "never_moved"), ignore.order = TRUE)
  expect_equal(summary$kept, 1800)
  expect_equal(summary$estimate, mean(run$position[201:2000]))
  expect_length(summary$acf, 51)          # lags 0 to 50
  expect_equal(summary$acf[1], 1)          # lag 0
  expect_true(summary$ess > 0 && summary$ess <= 2 * summary$kept)
  expect_false(summary$never_moved)
})

test_that("the defaults summarise the whole chain with no burn-in", {
  run <- run_chain("Drug trial", k = 14, n = 20, step_size = 0.25,
                   start = 0.5, iterations = 500, seed = 22)
  expect_identical(summarise_chain(run$position),
                   summarise_chain(run$position, burn_in = 0, upto = 500))
})

test_that("only iterations 1..upto are used", {
  run <- run_chain("Drug trial", k = 14, n = 20, step_size = 0.25,
                   start = 0.5, iterations = 1000, seed = 23)
  expect_identical(summarise_chain(run$position, burn_in = 100, upto = 600),
                   summarise_chain(run$position[1:600], burn_in = 100, upto = 600))
})

test_that("fewer than 20 kept iterations give NA for the estimate, ESS and acf", {
  chain <- cumsum(rnorm(100))
  summary <- summarise_chain(chain, burn_in = 90, upto = 100)
  expect_equal(summary$kept, 10)
  expect_true(is.na(summary$estimate))
  expect_true(is.na(summary$ess))
  expect_length(summary$acf, 51)
  expect_true(all(is.na(summary$acf)))
  # The acceptance rate still counts every iteration, including burn-in.
  expect_false(is.na(summary$acceptance_rate))
})

test_that("upto at or below the burn-in gives kept == 0", {
  chain <- cumsum(rnorm(100))
  for (upto in c(1, 30, 50)) {
    summary <- summarise_chain(chain, burn_in = 50, upto = upto)
    expect_equal(summary$kept, 0)
    expect_true(is.na(summary$estimate))
  }
})

test_that("a constant chain gives NA for ESS and acf, with no warnings or errors", {
  chain <- rep(0.5, 1000)
  expect_silent(summary <- summarise_chain(chain, burn_in = 100, upto = 1000))
  expect_true(is.na(summary$ess))
  expect_true(all(is.na(summary$acf)))
  expect_equal(summary$estimate, 0.5)
  expect_equal(summary$acceptance_rate, 0)
  expect_true(summary$never_moved)
})

test_that("a chain that moves during burn-in and then stays put never moved after burn-in", {
  chain <- c(seq(0, 1, length.out = 100), rep(1, 900))
  summary <- summarise_chain(chain, burn_in = 100, upto = 1000)
  expect_true(summary$never_moved)
  expect_true(is.na(summary$ess))
  expect_gt(summary$acceptance_rate, 0)
})

test_that("a Run that rejects every proposal is reported as never moved", {
  # Step size 5 on the Drug trial almost always lands outside (0, 1); with
  # seed 3, all 40 proposals are rejected.
  run <- run_chain("Drug trial", k = 14, n = 20, step_size = 5,
                   start = 0.5, iterations = 40, seed = 3)
  expect_false(any(run$accepted))
  expect_silent(summary <- summarise_chain(run$position, burn_in = 10, upto = 40))
  expect_true(summary$never_moved)
  expect_true(is.na(summary$ess))
})

test_that("the acceptance rate equals the mean of accepted over iterations 2..upto", {
  for (preset in c("Drug trial", "Standard normal", "Bimodal distribution")) {
    is_drug_trial <- preset == "Drug trial"
    run <- run_chain(preset,
                     k = if (is_drug_trial) 14, n = if (is_drug_trial) 20,
                     step_size = 0.8, start = if (is_drug_trial) 0.5 else 0,
                     iterations = 3000, seed = 24)
    for (upto in c(2, 25, 1000, 3000)) {
      summary <- summarise_chain(run$position, burn_in = 300, upto = upto)
      expect_equal(summary$acceptance_rate, mean(run$accepted[2:upto]),
                   label = paste(preset, "upto", upto))
    }
  }
})

test_that("upto = 1 has no acceptance rate yet", {
  expect_true(is.na(summarise_chain(c(0.3, 0.4, 0.5), burn_in = 0, upto = 1)$acceptance_rate))
})

test_that("with 20 to 50 kept iterations, the acf is NA beyond the last computable lag", {
  chain <- cumsum(rnorm(130))
  summary <- summarise_chain(chain, burn_in = 100, upto = 130)
  expect_equal(summary$kept, 30)
  expect_false(anyNA(summary$acf[1:30]))   # lags 0 to 29
  expect_true(all(is.na(summary$acf[31:51])))
  expect_false(is.na(summary$ess))
})
