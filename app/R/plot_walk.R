# Walk panel: the true curve, the current position, and the trail of the last
# 50 proposals up to the viewed iteration (green accepted, red rejected,
# fading with age; the latest drawn larger). Proposals outside the plotting
# range are drawn as crosses clamped to its edge, so they never disappear.

trail_length <- 50
accepted_colour <- "#1a9850"
rejected_colour <- "#d73027"

plot_walk <- function(run, viewed) {
  target <- target_of_run(run)
  range <- target$plot_range
  grid <- seq(range[1], range[2], length.out = 401)
  curve <- target$true_curve(grid)
  y_max <- max(curve) * 1.15
  x_label <- if (attr(run, "preset") == "Drug trial") "p" else "x"

  par(mar = c(4, 4, 1, 1))
  plot(grid, curve, type = "l", lwd = 2, col = "grey30",
       xlim = range, ylim = c(0, y_max), xaxs = "i",
       xlab = x_label, ylab = "Density")

  # The trail, oldest first so the latest proposal is drawn on top.
  trail <- max(1, viewed - trail_length + 1):viewed
  proposal <- run$proposal[trail]
  age <- viewed - trail                              # 0 for the latest
  outside <- proposal < range[1] | proposal > range[2]
  shown_at <- pmin(pmax(proposal, range[1]), range[2])
  height <- ifelse(outside, 0.03 * y_max, target$true_curve(shown_at))
  colour <- ifelse(run$accepted[trail], accepted_colour, rejected_colour)
  alpha <- 1 - age / trail_length
  points(shown_at, height,
         pch = ifelse(outside, 4, 19),
         cex = ifelse(age == 0, 2.2, 1.1),
         lwd = ifelse(outside, 2, 1),
         col = mapply(grDevices::adjustcolor, colour, alpha.f = alpha))

  # The current position: where the latest proposal was made from.
  current <- run$current[viewed]
  current_at <- min(max(current, range[1]), range[2])
  points(current_at, target$true_curve(current_at), pch = 21, cex = 2.2,
         bg = "black", col = "white", lwd = 1.5)
}

# The r and u readout printed under the walk panel, for the proposal at the
# viewed iteration. Accept when u < r.
walk_readout <- function(run, viewed) {
  log_r <- run$log_r[viewed]
  u <- exp(run$log_u[viewed])
  r_text <- if (log_r == -Inf) "r = 0 (outside support)" else
    paste("r =", format(signif(exp(log_r), 3), scientific = exp(log_r) >= 1e5))
  outcome <- if (run$accepted[viewed]) "accepted" else "rejected"
  sprintf("Iteration %d: %s, u = %.3f, %s", viewed, r_text, u, outcome)
}
