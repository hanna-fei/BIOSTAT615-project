# Histogram panel: positions from iterations burn_in + 1..viewed on the
# density scale, with the true curve always drawn over them. The axes are
# fixed (the preset's plotting range, and 1.6 times the peak of the true
# curve) so the plot does not rescale during playback.
plot_histogram <- function(run, burn_in, viewed) {
  target <- target_of_run(run)
  range <- target$plot_range
  grid <- seq(range[1], range[2], length.out = 401)
  curve <- target$true_curve(grid)
  y_max <- 1.6 * max(curve)

  par(mar = c(4, 4, 1, 1))
  plot(NA, xlim = range, ylim = c(0, y_max), xaxs = "i",
       xlab = if (attr(run, "preset") == "Drug trial") "p" else "x",
       ylab = "Density")

  if (viewed > burn_in) {
    kept <- run$position[(burn_in + 1):viewed]
    # 40 bins across the plotting range, extended in whole bins to cover any
    # positions outside it (e.g. a starting point far out in a tail).
    width <- diff(range) / 40
    low <- range[1] - width * ceiling(max(0, range[1] - min(kept)) / width)
    high <- range[2] + width * ceiling(max(0, max(kept) - range[2]) / width)
    bins <- graphics::hist(kept, breaks = seq(low, high, by = width), plot = FALSE)
    plot(bins, freq = FALSE, add = TRUE, col = "#9ecae1", border = "white")
  } else {
    text(mean(range), 0.85 * y_max,
         sprintf("Collecting after burn-in (iteration %d)…", burn_in + 1),
         col = "grey40")
  }

  lines(grid, curve, lwd = 2, col = "grey20")
}
