# Trace panel: position against iteration for 1..viewed, with the burn-in
# shaded. Both axes are fixed for the whole Run so the plot does not rescale
# during playback.
plot_trace <- function(run, burn_in, viewed) {
  target <- target_of_run(run)
  iterations <- nrow(run)
  y_range <- range(c(target$plot_range, run$position))

  par(mar = c(4, 4, 1, 1))
  plot(NA, xlim = c(1, iterations), ylim = y_range, xaxs = "i",
       xlab = "Iteration", ylab = "Position")
  if (burn_in > 0) {
    rect(0, y_range[1] - diff(y_range), burn_in + 0.5,
         y_range[2] + diff(y_range), col = "grey90", border = NA)
  }
  box()
  shown <- seq_len(viewed)
  lines(shown, run$position[shown], col = "grey20")
}
