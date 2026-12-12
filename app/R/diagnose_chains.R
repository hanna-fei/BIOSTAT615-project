# Chain Doctor diagnostics: one row per parameter with its mean, SD, split
# R-hat, ESS, status (green, yellow or red: the worst of its checks) and the
# problems found. Takes the output of read_draws().

# Status thresholds from SPEC.md. Each check is green, yellow or red.
status_levels <- c("green", "yellow", "red")

rhat_status <- function(rhat) {
  if (is.na(rhat)) NA_character_ else
    if (rhat < 1.01) "green" else if (rhat <= 1.05) "yellow" else "red"
}

ess_status <- function(ess) {
  if (is.na(ess)) NA_character_ else
    if (ess >= 400) "green" else if (ess >= 100) "yellow" else "red"
}

draws_status <- function(draws_per_chain) {
  if (draws_per_chain >= 500) "green" else if (draws_per_chain >= 200) "yellow" else "red"
}

worst_status <- function(statuses) {
  statuses <- statuses[!is.na(statuses)]
  status_levels[max(match(statuses, status_levels))]
}

# Split R-hat (Gelman et al., BDA3, ch. 11): split each chain in half, then
# compare the variance between and within the 2m half-chains. With an odd
# number of draws per chain the middle draw is left out, as posterior does.
# NA with only one chain, or when the half-chains have no variance.
split_rhat <- function(values, chain) {
  chains <- split(values, chain)
  if (length(chains) < 2) return(NA_real_)

  n_per_chain <- length(chains[[1]])
  half <- n_per_chain %/% 2
  halves <- unlist(lapply(chains, function(x) {
    list(x[seq_len(half)], x[(n_per_chain - half + 1):n_per_chain])
  }), recursive = FALSE)

  means <- vapply(halves, mean, numeric(1))
  within <- mean(vapply(halves, stats::var, numeric(1)))
  if (!is.finite(within) || within == 0) return(NA_real_)
  between <- half * stats::var(means)
  sqrt((between / within + half - 1) / half)
}

# ESS of a parameter: the sum over chains of each chain's ESS, from the same
# Geyer computation as the Explorer (summarise_chain). NA if any chain's ESS
# is NA (e.g. a chain that never moved).
chains_ess <- function(values, chain) {
  sum(vapply(split(values, chain), function(x) summarise_chain(x)$ess, numeric(1)))
}

diagnose_chains <- function(draws) {
  chain <- draws$chain
  n_chains <- length(unique(chain))
  draws_per_chain <- nrow(draws$draws) / n_chains

  rows <- lapply(names(draws$draws), function(parameter) {
    values <- draws$draws[[parameter]]
    rhat <- split_rhat(values, chain)
    ess <- chains_ess(values, chain)

    checks <- c(rhat = rhat_status(rhat), ess = ess_status(ess),
                too_short = draws_status(draws_per_chain))
    problems <- names(checks)[!is.na(checks) & checks != "green"]

    data.frame(
      parameter = parameter,
      chains = n_chains,
      draws_per_chain = draws_per_chain,
      mean = mean(values),
      sd = stats::sd(values),
      rhat = rhat,
      ess = ess,
      status = worst_status(checks),
      problems = I(list(problems)),
      stringsAsFactors = FALSE
    )
  })
  do.call(rbind, rows)
}
