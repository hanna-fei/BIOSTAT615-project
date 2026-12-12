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

# The verdict, in three parts so that no advice is repeated per parameter:
#   overall     one sentence about the whole file (too few draws, or all fine)
#   parameters  one entry per parameter with a problem, worst first: what is
#               wrong with it, with its numbers (at most `max_parameters`;
#               `hidden` counts the rest, `fine` counts the green ones)
#   fixes       what to do, once per kind of problem found, in problem_order
# Parameter names are wrapped in backticks; the UI shows them as code, and
# shows "R-hat" as the R-hat symbol.
write_verdict <- function(diagnosis, max_parameters = 6) {
  draws_per_chain <- diagnosis$draws_per_chain[1]
  total_draws <- diagnosis$chains[1] * draws_per_chain
  has_problem <- lengths(diagnosis$problems) > 0
  too_short <- any(vapply(diagnosis$problems, function(p) "too_short" %in% p, logical(1)))

  if (!any(has_problem)) {
    return(list(
      overall = "All parameters look fine: the chains agree (R-hat below 1.01) and each has at least 400 effective draws.",
      parameters = list(), hidden = 0, fine = nrow(diagnosis), fixes = list()))
  }

  overall <- if (too_short) {
    sprintf("Only %s draws per chain, too few to trust any diagnostic.",
            format(draws_per_chain, big.mark = ","))
  } else if (nrow(diagnosis) == 1) {
    sprintf("`%s` has problems.", diagnosis$parameter)
  } else {
    sprintf("%d of %d parameters %s problems.", sum(has_problem), nrow(diagnosis),
            if (sum(has_problem) == 1) "has" else "have")
  }

  # What is wrong with one parameter. An ESS finding is left out when the ESS
  # is at least the number of draws: ESS < 400 with ESS >= draws means fewer
  # than 400 draws in total, which always triggers the too-short problem.
  # (Stan's draws can be anti-correlated, so ESS can exceed the draws.)
  findings_for <- function(row) {
    problems <- row$problems[[1]]
    findings <- character(0)
    if ("rhat" %in% problems) {
      findings <- c(findings, sprintf(
        "The chains landed in different places (R-hat %.3f), so they have not found the same answer.",
        row$rhat))
    }
    if ("ess" %in% problems && !is.na(row$ess) && row$ess < total_draws) {
      findings <- c(findings, sprintf(
        "Its %s draws carry as much information about its mean as about %s independent draws.",
        format(total_draws, big.mark = ","), format(round(row$ess), big.mark = ",")))
    }
    if (length(findings) == 0) findings <- "Nothing beyond the short run."
    findings
  }

  ordered <- diagnosis[parameter_severity(diagnosis), ]
  ordered <- ordered[lengths(ordered$problems) > 0, ]
  shown <- utils::head(ordered, max_parameters)
  parameters <- lapply(seq_len(nrow(shown)), function(i) {
    list(parameter = shown$parameter[i], status = shown$status[i],
         problem = main_problem(shown[i, ]), findings = findings_for(shown[i, ]))
  })

  fix_text <- c(
    too_short = "Too few draws: run longer, so each chain has at least 500 draws.",
    rhat = "Chains disagree: try more iterations, starting points closer together, or check whether the target has more than one mode.",
    ess = "Slow mixing: each draw mostly repeats the one before. Run more iterations; thinning does not help."
  )
  found <- unique(unlist(diagnosis$problems))
  fixes <- lapply(intersect(c("too_short", problem_order), found), function(problem) {
    list(problem = problem, text = fix_text[[problem]])
  })

  list(overall = overall, parameters = parameters,
       hidden = nrow(ordered) - nrow(shown), fine = sum(!has_problem), fixes = fixes)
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
