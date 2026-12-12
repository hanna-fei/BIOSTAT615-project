# Input checks made before run_chain is called. Returns NULL when the settings
# are valid, or the message to show while the Run button is disabled.
validate_inputs <- function(preset, k, n, start, iterations, burn_in, seed) {
  is_whole <- function(x) {
    is.numeric(x) && length(x) == 1 && is.finite(x) && x == round(x)
  }

  if (preset == "Drug trial") {
    if (!is_whole(k) || !is_whole(n)) return("k and n must be whole numbers")
    if (n < 1) return("n must be at least 1")
    if (k < 0 || k > n) return("k must be between 0 and n")
  }

  target <- get_target(preset, k, n)
  if (!is.numeric(start) || length(start) != 1 || is.na(start) ||
      !is.finite(target$log_target(start))) {
    return(target$support_message)
  }

  if (!is_whole(iterations) || iterations < 10 || iterations > 20000) {
    return("Iterations must be a whole number from 10 to 20,000")
  }

  if (!is_whole(burn_in) || burn_in < 0 || burn_in > iterations - 1) {
    return(sprintf("Burn-in must be a whole number from 0 to %d", iterations - 1))
  }

  if (!is_whole(seed)) return("Seed must be a whole number")

  NULL
}
