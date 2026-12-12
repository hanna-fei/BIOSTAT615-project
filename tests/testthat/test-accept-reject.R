# Layer 2: the accept/reject rule.
# Every row of a Run must follow Metropolis-Hastings exactly: accept when
# log u < log r, record the proposal on acceptance and the current position
# again on rejection, and never produce NaN. The general rules are checked on
# every preset; out-of-range proposals only exist for the Drug trial.

# One Run per preset. Each step size gives a mix of accepts and rejects, and
# for the Drug trial, step size 0.5 from p = 0.5 sends many proposals outside
# (0, 1), so the out-of-support branch is exercised too.
layer2_runs <- list(
  "Drug trial" = run_chain("Drug trial", k = 14, n = 20, step_size = 0.5,
                           start = 0.5, iterations = 500, seed = 1),
  "Standard normal" = run_chain("Standard normal", step_size = 2.4,
                                start = 0, iterations = 500, seed = 2),
  "Bimodal distribution" = run_chain("Bimodal distribution", step_size = 1,
                                     start = -3, iterations = 500, seed = 3)
)

for (preset in names(layer2_runs)) {
  run <- layer2_runs[[preset]]

  test_that(paste0(preset, ": a Run has one row per iteration with the documented columns"), {
    expect_s3_class(run, "data.frame")
    expect_equal(nrow(run), 500)
    expect_named(run, c("iteration", "current", "proposal", "log_r",
                        "log_u", "accepted", "position"))
    expect_equal(run$iteration, 1:500)
    expect_type(run$accepted, "logical")
  })

  test_that(paste0(preset, ": a proposal is accepted exactly when log u < log r"), {
    expect_identical(run$accepted, run$log_u < run$log_r)
    # Both outcomes actually occur, so the check above is not vacuous.
    expect_true(any(run$accepted))
    expect_true(any(!run$accepted))
  })

  test_that(paste0(preset, ": a proposal with r >= 1 is always accepted"), {
    uphill <- run$log_r >= 0
    expect_true(any(uphill))
    expect_true(all(run$accepted[uphill]))
  })

  test_that(paste0(preset, ": no column of a Run ever contains NaN"), {
    for (column in names(run)) {
      expect_false(any(is.nan(run[[column]])), label = column)
    }
  })

  test_that(paste0(preset, ": a rejected proposal records the current position again"), {
    rejected <- !run$accepted
    expect_identical(run$position[rejected], run$current[rejected])
  })

  test_that(paste0(preset, ": an accepted proposal becomes the new position"), {
    accepted <- run$accepted
    expect_identical(run$position[accepted], run$proposal[accepted])
  })

  test_that(paste0(preset, ": each iteration starts where the previous one ended"), {
    expect_identical(run$current[1], attr(run, "start"))
    expect_identical(run$current[-1], run$position[-nrow(run)])
  })
}

test_that("a Run stores its settings as attributes", {
  run <- run_chain("Drug trial", k = 14, n = 20, step_size = 0.1,
                   start = 0.5, iterations = 50, seed = 7)
  expect_equal(attr(run, "preset"), "Drug trial")
  expect_equal(attr(run, "k"), 14)
  expect_equal(attr(run, "n"), 20)
  expect_equal(attr(run, "step_size"), 0.1)
  expect_equal(attr(run, "start"), 0.5)
  expect_equal(attr(run, "iterations"), 50)
  expect_equal(attr(run, "seed"), 7)

  # k and n belong to the Drug trial only; other presets store NA. (Reading
  # attr(run, "n") must never fall through to the data frame's "names".)
  normal <- run_chain("Standard normal", step_size = 1, start = 0,
                      iterations = 10, seed = 7)
  expect_equal(attr(normal, "preset"), "Standard normal")
  expect_identical(attr(normal, "k"), NA)
  expect_identical(attr(normal, "n"), NA)
})

test_that("an out-of-range Drug trial proposal has r = 0 and is always rejected", {
  run <- layer2_runs[["Drug trial"]]
  outside <- run$proposal <= 0 | run$proposal >= 1
  expect_true(any(outside))
  expect_true(all(run$log_r[outside] == -Inf))
  expect_false(any(run$accepted[outside]))
  # The chain itself never leaves the support.
  expect_true(all(run$position > 0 & run$position < 1))
})

test_that("a starting point outside the support is refused", {
  for (bad_start in c(0, 1, -0.2, 1.5)) {
    expect_error(
      run_chain("Drug trial", k = 14, n = 20, step_size = 0.1,
                start = bad_start, iterations = 10, seed = 1),
      "Starting point must be between 0 and 1"
    )
  }
  for (preset in c("Standard normal", "Bimodal distribution")) {
    for (bad_start in c(Inf, -Inf, NaN)) {
      expect_error(
        run_chain(preset, step_size = 0.1, start = bad_start,
                  iterations = 10, seed = 1),
        "Starting point must be a finite number"
      )
    }
  }
})
