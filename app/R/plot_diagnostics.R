# Diagnostics panel: the numbers (acceptance rate, ESS, estimate next to the
# true mean) as text, and the autocorrelation plot for lags 0 to 50 with the
# y-axis fixed at [-0.2, 1]. Both take the output of summarise_chain.

dash <- "—"

diagnostics_lines <- function(summary, target) {
  acceptance <- if (is.na(summary$acceptance_rate)) dash else
    sprintf("%.1f%%", 100 * summary$acceptance_rate)

  ess <- if (summary$never_moved) "Chain never moved" else
    if (is.na(summary$ess)) dash else format(round(summary$ess), big.mark = ",")

  estimate <- if (is.na(summary$estimate)) dash else sprintf("%.3f", summary$estimate)
  true_mean <- sprintf("%.3f", target$true_mean)
  if (!is.null(target$true_mean_label)) {
    true_mean <- paste0(true_mean, " (", target$true_mean_label, ")")
  }

  c(paste("Acceptance rate:", acceptance),
    paste("ESS:", ess),
    paste0("Estimated mean: ", estimate, " | True mean: ", true_mean))
}

plot_diagnostics <- function(summary) {
  par(mar = c(4, 4, 1, 1))
  plot(NA, xlim = c(0, 50), ylim = c(-0.2, 1),
       xlab = "Lag", ylab = "Autocorrelation")
  abline(h = 0, col = "grey60")

  if (summary$never_moved) {
    text(25, 0.4, "Chain never moved", col = "grey40")
  } else if (all(is.na(summary$acf))) {
    text(25, 0.4, dash, col = "grey40", cex = 2)
  } else {
    lags <- 0:50
    segments(lags, 0, lags, summary$acf, lwd = 3, col = "#3182bd", lend = 1)
  }
}
