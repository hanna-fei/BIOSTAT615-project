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

# Split each chain in half (BDA3, ch. 11), giving 2m half-chains of equal
# length. With an odd number of draws per chain the middle draw is left out,
# as posterior does.
split_halves <- function(values, chain) {
  chains <- split(values, chain)
  n_per_chain <- length(chains[[1]])
  half <- n_per_chain %/% 2
  unlist(lapply(chains, function(x) {
    list(x[seq_len(half)], x[(n_per_chain - half + 1):n_per_chain])
  }), recursive = FALSE)
}

# Split R-hat: compare the variance between and within the half-chains.
# NA with only one chain, or when the half-chains have no variance.
split_rhat <- function(values, chain) {
  if (length(unique(chain)) < 2) return(NA_real_)
  halves <- split_halves(values, chain)
  half <- length(halves[[1]])

  means <- vapply(halves, mean, numeric(1))
  within <- mean(vapply(halves, stats::var, numeric(1)))
  if (!is.finite(within) || within == 0) return(NA_real_)
  between <- half * stats::var(means)
  sqrt((between / within + half - 1) / half)
}

# Multi-chain ESS (BDA3, ch. 11): combine the half-chains' autocovariances
# into one autocorrelation per lag,
#   rho_t = 1 - (W - mean autocovariance at lag t) / var_plus,
# so chains that disagree (var_plus > W) lower the ESS. The sum is truncated
# with Geyer's initial positive sequence, the same code as summarise_chain.
# Basic, not rank-normalised: simpler than Stan's ESS. Works with one chain
# (its two halves). NA when the half-chains have no variance.
multi_chain_ess <- function(values, chain) {
  halves <- split_halves(values, chain)
  half <- length(halves[[1]])
  if (half < 3) return(NA_real_)

  mean_autocovariance <- rowMeans(vapply(halves, autocovariances, numeric(half)))
  within <- mean_autocovariance[1] * half / (half - 1)
  if (!is.finite(within) || within == 0) return(NA_real_)
  var_plus <- within * (half - 1) / half
  if (length(halves) > 1) var_plus <- var_plus + stats::var(vapply(halves, mean, numeric(1)))

  rho <- 1 - (within - mean_autocovariance) / var_plus
  rho[1] <- 1
  length(halves) * half / geyer_autocorrelation_time(rho)
}

diagnose_chains <- function(draws) {
  chain <- draws$chain
  n_chains <- length(unique(chain))
  draws_per_chain <- nrow(draws$draws) / n_chains

  rows <- lapply(names(draws$draws), function(parameter) {
    values <- draws$draws[[parameter]]
    rhat <- split_rhat(values, chain)
    ess <- multi_chain_ess(values, chain)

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
