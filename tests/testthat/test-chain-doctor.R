# Chain Doctor: read_draws() and diagnose_chains().
# R-hat and ESS are checked against posterior (used by the tests only, never
# by the app): split R-hat against posterior::rhat_basic() and the
# multi-chain ESS against posterior::ess_basic(), on the four example files.

set.seed(615)  # for the small made-up draws files below

example_path <- function(name) test_path("..", "..", "app", "examples", paste0(name, ".csv"))
example_names <- c("healthy", "chains_disagree", "sticky", "too_short")

# A draws file written to a temporary CSV.
write_draws <- function(table) {
  path <- tempfile(fileext = ".csv")
  write.csv(table, path, row.names = FALSE)
  path
}

# The example file's parameter as an iterations x chains matrix, as posterior wants.
as_chain_matrix <- function(draws) {
  matrix(draws$draws[[1]], ncol = length(unique(draws$chain)))
}

# ---- read_draws ------------------------------------------------------------

test_that("a posterior-format draws file loads with its chains and parameters", {
  draws <- read_draws(example_path("healthy"))
  expect_null(draws$error)
  expect_length(draws$notes, 0)
  expect_named(draws$draws, "p")                     # .chain, .iteration, .draw dropped
  expect_equal(sort(unique(draws$chain)), 1:4)
  expect_equal(as.vector(table(draws$chain)), rep(2000, 4))
})

test_that("lp__ and non-numeric columns are not parameters", {
  path <- write_draws(data.frame(.chain = rep(1:2, each = 20), mu = rnorm(40),
                                 lp__ = rnorm(40), label = "a"))
  draws <- read_draws(path)
  expect_null(draws$error)
  expect_named(draws$draws, "mu")
  expect_match(draws$notes, "non-numeric columns: label", all = FALSE)
})

test_that("a file with no .chain column loads as one chain, with a note", {
  path <- write_draws(data.frame(mu = rnorm(50), sigma = rexp(50)))
  draws <- read_draws(path)
  expect_null(draws$error)
  expect_equal(unique(draws$chain), 1)
  expect_match(draws$notes, "R-hat needs at least 2 chains", all = FALSE)
})

test_that("each problem with a file gives its message instead of an error", {
  empty <- tempfile(fileext = ".csv")
  file.create(empty)
  expect_match(read_draws(empty)$error, "could not be read")

  text_only <- write_draws(data.frame(.chain = rep(1:2, each = 20), label = "a"))
  expect_match(read_draws(text_only)$error, "No numeric parameter columns")

  with_missing <- write_draws(data.frame(.chain = rep(1:2, each = 20), mu = c(NA, rnorm(39))))
  expect_match(read_draws(with_missing)$error, "missing values \\(in mu\\)")

  too_few <- write_draws(data.frame(.chain = rep(1:2, each = 5), mu = rnorm(10)))
  expect_match(read_draws(too_few)$error, "at least 10 draws")

  unequal <- write_draws(data.frame(.chain = c(rep(1, 20), rep(2, 30)), mu = rnorm(50)))
  expect_match(read_draws(unequal)$error, "same number of draws")
})

test_that("at most 50 parameters are kept, with a note", {
  path <- write_draws(as.data.frame(matrix(rnorm(60 * 20), ncol = 60)))
  draws <- read_draws(path)
  expect_equal(ncol(draws$draws), 50)
  expect_match(draws$notes, "10 more were left out", all = FALSE)
})

# ---- diagnose_chains against posterior --------------------------------------

for (name in example_names) {
  test_that(paste0(name, ": split R-hat matches posterior::rhat_basic() within 0.005"), {
    draws <- read_draws(example_path(name))
    expect_lt(abs(diagnose_chains(draws)$rhat - posterior::rhat_basic(as_chain_matrix(draws))),
              0.005)
  })

  test_that(paste0(name, ": ESS is within 10% of posterior::ess_basic()"), {
    draws <- read_draws(example_path(name))
    reference <- posterior::ess_basic(as_chain_matrix(draws))
    expect_lt(abs(diagnose_chains(draws)$ess / reference - 1), 0.10)
  })
}

# ---- Each example file shows its problem --------------------------------------

test_that("Healthy: every status is green", {
  diagnosis <- diagnose_chains(read_draws(example_path("healthy")))
  expect_true(all(diagnosis$status == "green"))
  expect_length(unlist(diagnosis$problems), 0)
})

test_that("Chains disagree: R-hat is red", {
  diagnosis <- diagnose_chains(read_draws(example_path("chains_disagree")))
  expect_gt(diagnosis$rhat, 1.05)
  expect_equal(diagnosis$status, "red")
  expect_true("rhat" %in% diagnosis$problems[[1]])
})

test_that("Sticky: ESS is red, and R-hat is no worse than yellow", {
  diagnosis <- diagnose_chains(read_draws(example_path("sticky")))
  expect_lt(diagnosis$ess, 100)
  expect_lte(diagnosis$rhat, 1.05)
  expect_true("ess" %in% diagnosis$problems[[1]])
})

test_that("Too short: the too-short problem appears", {
  diagnosis <- diagnose_chains(read_draws(example_path("too_short")))
  expect_equal(diagnosis$draws_per_chain, 100)
  expect_true("too_short" %in% diagnosis$problems[[1]])
  expect_equal(diagnosis$status, "red")
})

test_that("one-chain input has R-hat NA, with no warnings", {
  path <- write_draws(data.frame(mu = rnorm(600)))
  expect_no_warning(diagnosis <- diagnose_chains(read_draws(path)))
  expect_true(is.na(diagnosis$rhat))
  expect_false(is.na(diagnosis$ess))
})
