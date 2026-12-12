# Targets: one constructor per preset. Each returns the same list:
#
#   preset           the preset's display name
#   log_target(x)    log of the target up to a constant; -Inf outside the support
#   true_curve(x)    the exact, normalized density (for the walk and histogram panels)
#   true_mean        the target's exact mean
#   true_mean_label  how the true mean is printed in the diagnostics panel
#   default_start    the starting point the controls reset to for this preset
#   plot_range       fixed x-axis range for the walk and histogram panels
#   in_support(x)    TRUE where the target is positive
#   support_message  shown when the starting point is outside the support

# Drug trial: k successes in n patients, flat prior on the response rate p.
# The target is the binomial likelihood without its constant,
#   f(p) = p^k (1 - p)^(n - k)  on (0, 1),
# whose normalized form is Beta(k + 1, n - k + 1) with mean (k + 1) / (n + 2).
target_drug_trial <- function(k, n) {
  in_support <- function(p) p > 0 & p < 1

  log_target <- function(p) {
    out <- rep(-Inf, length(p))
    inside <- in_support(p)
    p_in <- p[inside]
    out[inside] <- k * log(p_in) + (n - k) * log1p(-p_in)
    out
  }

  list(
    preset = "Drug trial",
    log_target = log_target,
    true_curve = function(p) stats::dbeta(p, k + 1, n - k + 1),
    true_mean = (k + 1) / (n + 2),
    true_mean_label = sprintf("%d/%d", as.integer(k + 1), as.integer(n + 2)),
    default_start = 0.5,
    plot_range = c(0, 1),
    in_support = in_support,
    support_message = "Starting point must be between 0 and 1"
  )
}

# Standard normal: f(x) = exp(-x^2 / 2) on the whole real line, whose
# normalized form is N(0, 1) with mean 0.
target_standard_normal <- function() {
  in_support <- function(x) is.finite(x)

  log_target <- function(x) {
    out <- rep(-Inf, length(x))
    inside <- in_support(x)
    out[inside] <- -x[inside]^2 / 2
    out
  }

  list(
    preset = "Standard normal",
    log_target = log_target,
    true_curve = function(x) stats::dnorm(x),
    true_mean = 0,
    true_mean_label = NULL,
    default_start = 0,
    plot_range = c(-4, 4),
    in_support = in_support,
    support_message = "Starting point must be a finite number"
  )
}

# Bimodal distribution: a 30/70 mixture of Normal(-3, 1) and Normal(3, 1),
#   f(x) = 0.3 phi(x + 3) + 0.7 phi(x - 3),
# with mean 0.3 * (-3) + 0.7 * 3 = 1.2.
target_bimodal <- function() {
  weights <- c(0.3, 0.7)
  means <- c(-3, 3)

  in_support <- function(x) is.finite(x)

  # log f computed with log-sum-exp, so that far from both modes it stays
  # finite instead of underflowing to log(0) = -Inf.
  log_target <- function(x) {
    out <- rep(-Inf, length(x))
    inside <- in_support(x)
    x_in <- x[inside]
    log_a <- log(weights[1]) + stats::dnorm(x_in, means[1], 1, log = TRUE)
    log_b <- log(weights[2]) + stats::dnorm(x_in, means[2], 1, log = TRUE)
    log_max <- pmax(log_a, log_b)
    out[inside] <- log_max + log(exp(log_a - log_max) + exp(log_b - log_max))
    out
  }

  list(
    preset = "Bimodal distribution",
    log_target = log_target,
    true_curve = function(x) {
      weights[1] * stats::dnorm(x, means[1], 1) +
        weights[2] * stats::dnorm(x, means[2], 1)
    },
    true_mean = sum(weights * means),
    true_mean_label = NULL,
    default_start = -3,
    plot_range = c(-6.5, 6.5),
    in_support = in_support,
    support_message = "Starting point must be a finite number"
  )
}

# The target a Run was made from, rebuilt from the Run's stored settings.
target_of_run <- function(run) {
  get_target(attr(run, "preset"), attr(run, "k"), attr(run, "n"))
}

# Look up a preset by its display name. k and n are used only by the Drug trial.
get_target <- function(preset, k = NULL, n = NULL) {
  switch(
    preset,
    "Drug trial" = target_drug_trial(k, n),
    "Standard normal" = target_standard_normal(),
    "Bimodal distribution" = target_bimodal(),
    stop("Unknown preset: ", preset, call. = FALSE)
  )
}
