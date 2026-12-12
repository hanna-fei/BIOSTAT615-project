# Chain Doctor input: read a draws file (a CSV of MCMC draws, one row per
# draw, one column per parameter, plus an optional .chain column), e.g. what
#   write.csv(posterior::as_draws_df(fit), "draws.csv", row.names = FALSE)
# writes for brms, rstanarm or cmdstanr.
#
# Never throws: problems come back as a message. Returns a list with
#   error   NULL, or the message to show instead of any results
#   notes   character vector of things worth telling the user
#   chain   chain label for each draw (all 1 when there is no .chain column)
#   draws   data frame, one numeric column per parameter
read_draws <- function(path, max_parameters = 50, min_draws_per_chain = 10) {
  failure <- function(message) {
    list(error = message, notes = character(0), chain = integer(0),
         draws = data.frame())
  }

  # Warnings (such as a missing final newline) are harmless; only a file that
  # cannot be parsed at all counts as unreadable.
  table <- tryCatch(
    suppressWarnings(utils::read.csv(path, check.names = FALSE,
                                     stringsAsFactors = FALSE)),
    error = function(e) NULL
  )
  if (is.null(table) || ncol(table) == 0 || nrow(table) == 0) {
    return(failure("This file could not be read as a CSV of draws."))
  }

  notes <- character(0)

  if (".chain" %in% names(table)) {
    chain <- table[[".chain"]]
  } else {
    chain <- rep(1L, nrow(table))
    notes <- c(notes, "No .chain column, so the draws are treated as one chain. R-hat needs at least 2 chains.")
  }

  # Bookkeeping columns (.chain, .iteration, .draw, ...) and lp__ are not parameters.
  candidates <- table[, !startsWith(names(table), ".") & names(table) != "lp__",
                      drop = FALSE]
  numeric_columns <- vapply(candidates, is.numeric, logical(1))
  if (any(!numeric_columns)) {
    notes <- c(notes, paste0("Left out non-numeric columns: ",
                             paste(names(candidates)[!numeric_columns], collapse = ", "), "."))
  }
  draws <- candidates[, numeric_columns, drop = FALSE]

  if (ncol(draws) == 0) {
    return(failure("No numeric parameter columns were found in this file."))
  }

  missing <- vapply(draws, anyNA, logical(1))
  if (any(missing) || anyNA(chain)) {
    where <- if (any(missing)) paste(names(draws)[missing], collapse = ", ") else ".chain"
    return(failure(paste0("This file has missing values (in ", where, ").")))
  }

  draws_per_chain <- table(chain)
  if (length(unique(draws_per_chain)) > 1) {
    return(failure("Every chain must have the same number of draws."))
  }
  if (draws_per_chain[[1]] < min_draws_per_chain) {
    return(failure(sprintf("Each chain needs at least %d draws; this file has %d per chain.",
                           min_draws_per_chain, draws_per_chain[[1]])))
  }

  if (ncol(draws) > max_parameters) {
    notes <- c(notes, sprintf("Showing the first %d parameters; %d more were left out.",
                              max_parameters, ncol(draws) - max_parameters))
    draws <- draws[, seq_len(max_parameters), drop = FALSE]
  }

  list(error = NULL, notes = notes, chain = chain, draws = draws)
}
