# Chain Doctor trace plot for one parameter: one coloured line per chain.
chain_colours <- c("#0072B2", "#E69F00", "#009E73", "#CC79A7",
                   "#56B4E9", "#D55E00", "#F0E442", "#000000")

plot_chain_trace <- function(values, chain, parameter) {
  chains <- split(values, chain)
  colours <- rep_len(if (length(chains) == 1) "grey20" else chain_colours,
                     length(chains))
  draws_per_chain <- max(lengths(chains))

  par(mar = c(4, 4, 1, 1))
  plot(NA, xlim = c(1, draws_per_chain), ylim = range(values), xaxs = "i",
       xlab = "Iteration", ylab = parameter)
  for (i in seq_along(chains)) {
    lines(seq_along(chains[[i]]), chains[[i]],
          col = grDevices::adjustcolor(colours[i], alpha.f = 0.8))
  }
  if (length(chains) > 1) {
    legend("topright", legend = paste("Chain", names(chains)), col = colours,
           lwd = 2, bty = "n", horiz = TRUE, cex = 0.85)
  }
}
