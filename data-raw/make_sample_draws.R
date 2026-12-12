# Build the two sample draws files in sample-draws/: real Stan fits, exported
# the way a Chain Doctor user would export their own model's draws.
# Run from the repository root:  Rscript data-raw/make_sample_draws.R
#
# Needs rstanarm (and posterior), which are used here only: never by the app
# or the tests. rstanarm's Stan models are precompiled, so no C++ toolchain
# is needed. Stan output is reproducible with the same seed on the same
# machine and software versions, but can differ across them.
#
# The model is a Bayesian linear regression of fuel economy (mpg) on car
# weight (wt) and horsepower (hp), using R's built-in mtcars data.

library(rstanarm)

dir.create("sample-draws", showWarnings = FALSE)

# Healthy: 4 chains, 1,000 warmup + 1,000 kept draws each (rstanarm's
# defaults). Chain Doctor should show every parameter green.
fit <- stan_glm(mpg ~ wt + hp, data = mtcars, chains = 4, iter = 2000,
                seed = 615, refresh = 0)
write.csv(posterior::as_draws_df(fit), "sample-draws/mtcars_regression_draws.csv",
          row.names = FALSE)

# Too short: the same model with 60 warmup + 60 kept draws per chain. Stan
# itself warns that the chains did not converge; Chain Doctor should show
# red, led by the too-short sentence.
short <- stan_glm(mpg ~ wt + hp, data = mtcars, chains = 4, iter = 120,
                  seed = 615, refresh = 0)
write.csv(posterior::as_draws_df(short), "sample-draws/mtcars_regression_short_draws.csv",
          row.names = FALSE)
