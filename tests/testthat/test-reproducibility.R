# Layer 3: Runs are reproducible.
# The same settings and seed must give an identical Run (so results in the
# write-up, the video and the Run log can be reproduced), and the seed must
# actually matter.

presets <- list(
  list(preset = "Drug trial", k = 14, n = 20, step_size = 0.1, start = 0.5),
  list(preset = "Standard normal", k = NULL, n = NULL, step_size = 1, start = 0),
  list(preset = "Bimodal distribution", k = NULL, n = NULL, step_size = 1, start = -3)
)

make_run <- function(settings, seed, iterations = 1000) {
  run_chain(settings$preset, k = settings$k, n = settings$n,
            step_size = settings$step_size, start = settings$start,
            iterations = iterations, seed = seed)
}

for (settings in presets) {
  test_that(paste0(settings$preset, ": the same settings and seed give an identical Run"), {
    first <- make_run(settings, seed = 42)
    # Disturb the global random number stream in between: the Run must not
    # depend on anything that happened before it.
    runif(17)
    second <- make_run(settings, seed = 42)
    expect_identical(first, second)
  })

  test_that(paste0(settings$preset, ": changing only the seed gives a different Run"), {
    first <- make_run(settings, seed = 42)
    second <- make_run(settings, seed = 43)
    expect_false(identical(first$proposal, second$proposal))
    expect_false(identical(first$position, second$position))
  })
}

test_that("each iteration uses exactly one Normal and then one Uniform after a single set.seed", {
  # This fixed order is what lets seed 42 give the same Run in native R and
  # in webR. Replay the stream by hand and compare.
  step_size <- 0.25
  run <- run_chain("Drug trial", k = 14, n = 20, step_size = step_size,
                   start = 0.5, iterations = 200, seed = 42)

  set.seed(42)
  normal_draws <- numeric(200)
  uniform_draws <- numeric(200)
  for (i in 1:200) {
    normal_draws[i] <- rnorm(1, mean = 0, sd = step_size)
    uniform_draws[i] <- runif(1)
  }

  expect_equal(run$proposal - run$current, normal_draws, tolerance = 1e-12)
  expect_identical(run$log_u, log(uniform_draws))
})
