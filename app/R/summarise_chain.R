# Diagnostics for a chain: a plain numeric vector of positions (not a Run), so
# it works on any chain, including a Chain Doctor parameter.
#
# Considers iterations 1..upto and returns a list with
#   acceptance_rate  fraction of iterations 2..upto whose position differs from
#                    the previous one, burn-in included (NA when upto < 2)
#   kept             number of iterations after burn-in: max(0, upto - burn_in)
#   estimate         mean of the kept iterations
#   acf              autocorrelations of the kept iterations, lags 0 to 50
#                    (NA at lags the kept iterations are too short for)
#   ess              kept / (-1 + 2 * sum of Geyer's initial positive sequence)
#   never_moved      TRUE when at least 20 iterations are kept and all of them
#                    are the same value; the UI then shows "Chain never moved"
#
# With fewer than 20 kept iterations, estimate, acf and ess are NA (the UI
# shows "—"). When the kept iterations never move, acf and ess are NA.
#
# The app calls this on every playback frame, so it has to stay fast: the
# autocorrelations are computed with an FFT rather than lag by lag.
summarise_chain <- function(chain, burn_in = 0, upto = length(chain)) {
  min_kept <- 20
  acf_lags <- 50

  seen <- chain[seq_len(upto)]
  kept <- max(0, upto - burn_in)

  summary <- list(
    acceptance_rate = if (upto >= 2) mean(diff(seen) != 0) else NA_real_,
    kept = kept,
    estimate = NA_real_,
    acf = rep(NA_real_, acf_lags + 1),
    ess = NA_real_,
    never_moved = FALSE
  )

  if (kept < min_kept) {
    return(summary)
  }

  kept_chain <- seen[(upto - kept + 1):upto]
  summary$estimate <- mean(kept_chain)

  if (all(kept_chain == kept_chain[1])) {
    summary$never_moved <- TRUE
    return(summary)
  }

  rho <- autocorrelations(kept_chain)
  shown <- seq_len(min(length(rho), acf_lags + 1))
  summary$acf[shown] <- rho[shown]
  summary$ess <- kept / geyer_autocorrelation_time(rho)
  summary
}

# Autocovariances at every lag 0..(n - 1), using the same (biased, divide by
# n) estimator as stats::acf, coda and posterior. The chain is zero-padded to
# at least twice its length so the FFT gives the linear, not circular,
# autocovariance. (R's inverse FFT is unnormalised, hence the division by
# the padded length.)
autocovariances <- function(x) {
  n <- length(x)
  centred <- x - mean(x)
  padded_length <- stats::nextn(2 * n)
  transformed <- stats::fft(c(centred, rep(0, padded_length - n)))
  Re(stats::fft(Mod(transformed)^2, inverse = TRUE))[seq_len(n)] / padded_length / n
}

# Autocorrelations at every lag 0..(n - 1).
autocorrelations <- function(x) {
  autocovariance <- autocovariances(x)
  autocovariance / autocovariance[1]
}

# Integrated autocorrelation time with Geyer's initial positive sequence:
# pair up the autocorrelations as Gamma_m = rho_(2m) + rho_(2m+1), m = 0, 1, ...,
# keep pairs up to (not including) the first one that is not positive, and
# return -1 + 2 * sum(Gamma_m). This equals 1 + 2 * sum(rho_k, k >= 1) summed
# to the end of the last positive pair. Uses as many lags as the rule needs.
geyer_autocorrelation_time <- function(rho) {
  n_pairs <- length(rho) %/% 2
  pair_starts <- 2 * seq_len(n_pairs) - 1        # positions of rho_0, rho_2, ...
  gamma <- rho[pair_starts] + rho[pair_starts + 1]

  first_not_positive <- which(gamma <= 0)[1]
  n_kept_pairs <- if (is.na(first_not_positive)) n_pairs else first_not_positive - 1

  tau <- -1 + 2 * sum(gamma[seq_len(n_kept_pairs)])
  if (tau <= 0) NA_real_ else tau
}
