# Chain Doctor verdict: fixed sentences from SPEC.md, filled in with numbers,
# one per problem, worst parameters first. Also the Explorer settings that
# "See it happen" and "See the fix" load for each kind of problem.

# Which problem a parameter's status comes from, most important first when
# two checks are equally bad.
problem_order <- c("rhat", "ess", "too_short")

# How bad each parameter is, for ordering: status first, then how far the
# worst check is from its threshold.
parameter_severity <- function(diagnosis) {
  status_rank <- match(diagnosis$status, status_levels)
  rhat <- ifelse(is.na(diagnosis$rhat), 1, diagnosis$rhat)
  ess <- ifelse(is.na(diagnosis$ess), Inf, diagnosis$ess)
  order(-status_rank, -rhat, ess)
}

# The problem behind a parameter's status: the problem whose check is worst,
# with ties broken by problem_order. NA when the parameter is green.
main_problem <- function(row) {
  problems <- row$problems[[1]]
  if (length(problems) == 0) return(NA_character_)
  check_status <- c(rhat = rhat_status(row$rhat), ess = ess_status(row$ess),
                    too_short = draws_status(row$draws_per_chain))
  rank <- match(check_status[problems], status_levels)
  problems <- problems[order(-rank, match(problems, problem_order))]
  problems[1]
}

# The verdict as a character vector of sentences. Parameter names are wrapped
# in backticks; the UI shows them as code. At most `max_parameters` parameters
# get their own sentences; the rest are counted.
write_verdict <- function(diagnosis, max_parameters = 6) {
  draws_per_chain <- diagnosis$draws_per_chain[1]
  total_draws <- diagnosis$chains[1] * draws_per_chain
  any_problem <- any(lengths(diagnosis$problems) > 0)

  if (!any_problem) {
    return("All parameters look fine: the chains agree (R-hat below 1.01) and each has at least 400 effective draws.")
  }

  sentences <- character(0)
  if (any(vapply(diagnosis$problems, function(p) "too_short" %in% p, logical(1)))) {
    sentences <- c(sentences, sprintf(
      "Only %s draws per chain, too few to trust any diagnostic. Run longer.",
      format(draws_per_chain, big.mark = ",")))
  }

  # An ESS problem gets a sentence only when the ESS is below the number of
  # draws. ESS < 400 with ESS >= draws means fewer than 400 draws in total,
  # which always triggers the too-short problem, and that sentence already
  # says to run longer. (Stan's draws can be anti-correlated, so ESS can
  # exceed the number of draws.)
  ess_sentence <- function(row) {
    "ess" %in% row$problems[[1]] && !is.na(row$ess) && row$ess < total_draws
  }

  ordered <- diagnosis[parameter_severity(diagnosis), ]
  has_sentence <- vapply(seq_len(nrow(ordered)), function(i) {
    "rhat" %in% ordered$problems[[i]] || ess_sentence(ordered[i, ])
  }, logical(1))
  with_problems <- ordered[has_sentence, ]
  shown <- utils::head(with_problems, max_parameters)

  for (i in seq_len(nrow(shown))) {
    row <- shown[i, ]
    problems <- row$problems[[1]]
    if ("rhat" %in% problems) {
      sentences <- c(sentences, sprintf(
        "The chains for `%s` landed in different places (R-hat %.3f), so they have not found the same answer. Try more iterations, starting points closer together, or check whether the target has more than one mode.",
        row$parameter, row$rhat))
    }
    if (ess_sentence(row)) {
      sentences <- c(sentences, sprintf(
        "Your %s draws of `%s` carry as much information about its mean as about %s independent draws, because each draw mostly repeats the one before. Run more iterations; thinning does not help.",
        format(total_draws, big.mark = ","), row$parameter,
        format(round(row$ess), big.mark = ",")))
    }
  }

  hidden <- nrow(with_problems) - nrow(shown)
  if (hidden > 0) {
    sentences <- c(sentences, sprintf(
      "%d more parameter%s also %s problems; see the table.",
      hidden, if (hidden == 1) "" else "s", if (hidden == 1) "has" else "have"))
  }
  sentences
}

# Explorer settings for "See it happen" (the problem) and "See the fix".
explorer_examples <- list(
  rhat = list(
    happen = list(preset = "Bimodal distribution", step_size = 0.05, start = -3, iterations = 5000),
    fix = list(preset = "Bimodal distribution", step_size = 4, start = -3, iterations = 5000)
  ),
  ess = list(
    happen = list(preset = "Standard normal", step_size = 0.2, start = 0, iterations = 5000),
    fix = list(preset = "Standard normal", step_size = 2.4, start = 0, iterations = 5000)
  ),
  too_short = list(
    happen = list(preset = "Drug trial", step_size = 0.25, start = 0.5, iterations = 100),
    fix = list(preset = "Drug trial", step_size = 0.25, start = 0.5, iterations = 5000)
  )
)
