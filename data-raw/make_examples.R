# Build Chain Doctor's four example draws files with run_chain(), in
# posterior format (.chain, .iteration, .draw, then the parameter column).
# Run from the repository root:  Rscript data-raw/make_examples.R
# The CSVs are committed under app/examples/ so the browser app can load them.
#
# Seeds: chain c of a file uses seed (seed base + c). Healthy, Chains disagree
# and Too short use their seed base as given.
#
# Sticky is the exception, and its seeds were chosen. It is meant to show slow
# mixing: ESS red while R-hat stays no worse than yellow. With 4 chains,
# R-hat^2 is about 1 + 8 / ESS, so an ESS just under 100 puts R-hat right at
# the 1.05 boundary and many seed sets make it red. (At step size 0.2, 15 of
# 40 seed sets gave both.) The script tries seed bases 300, 310, 320, ... in
# order and keeps the first that shows slow mixing, and prints which one.

for (f in list.files("app/R", full.names = TRUE)) source(f)

examples <- list(
  # 1. Healthy: well-tuned Drug trial, dispersed starting points.
  healthy = list(preset = "Drug trial", k = 14, n = 20, step_size = 0.25,
                 starts = c(0.2, 0.4, 0.6, 0.8), iterations = 2000,
                 parameter = "p", seed_base = 100),
  # 2. Chains disagree: small step size on the Bimodal distribution, so
  #    chains started in different modes stay there.
  chains_disagree = list(preset = "Bimodal distribution", step_size = 0.05,
                         starts = c(-3, -3, 3, 3), iterations = 2000,
                         parameter = "x", seed_base = 200),
  # 3. Sticky: small step size on the Standard normal, so the chains mix
  #    slowly. Seed base chosen as described above.
  sticky = list(preset = "Standard normal", step_size = 0.2,
                starts = c(0, 0, 0, 0), iterations = 2000,
                parameter = "x", seed_base = 300,
                shows_problem = function(d) d$ess < 100 && d$rhat <= 1.05),
  # 4. Too short: the Healthy settings, but only 100 draws per chain.
  too_short = list(preset = "Drug trial", k = 14, n = 20, step_size = 0.25,
                   starts = c(0.2, 0.4, 0.6, 0.8), iterations = 100,
                   parameter = "p", seed_base = 400)
)

make_draws <- function(spec, seed_base) {
  chains <- lapply(seq_along(spec$starts), function(chain) {
    run <- run_chain(spec$preset, k = spec$k, n = spec$n,
                     step_size = spec$step_size, start = spec$starts[chain],
                     iterations = spec$iterations, seed = seed_base + chain)
    data.frame(.chain = chain, .iteration = seq_len(spec$iterations),
               value = run$position)
  })
  draws <- do.call(rbind, chains)
  draws$.draw <- seq_len(nrow(draws))
  draws <- draws[, c(".chain", ".iteration", ".draw", "value")]
  names(draws)[4] <- spec$parameter
  draws
}

diagnose_table <- function(draws) {
  diagnose_chains(list(chain = draws$.chain, draws = draws[4]))
}

dir.create("app/examples", showWarnings = FALSE)

for (name in names(examples)) {
  spec <- examples[[name]]
  seed_base <- spec$seed_base
  draws <- make_draws(spec, seed_base)

  if (!is.null(spec$shows_problem)) {
    while (!spec$shows_problem(diagnose_table(draws))) {
      seed_base <- seed_base + 10
      draws <- make_draws(spec, seed_base)
    }
  }

  path <- file.path("app/examples", paste0(name, ".csv"))
  utils::write.csv(draws, path, row.names = FALSE)
  result <- diagnose_table(draws)
  cat(sprintf("wrote %-32s seed base %d | R-hat %.3f | ESS %.0f | status %s\n",
              path, seed_base, result$rhat, result$ess, result$status))
}
