# Metropolis-Hastings Explorer and Chain Doctor

[![tests](https://github.com/hanna-fei/BIOSTAT615-project/actions/workflows/tests.yml/badge.svg)](https://github.com/hanna-fei/BIOSTAT615-project/actions/workflows/tests.yml)

**Open the app: https://hanna-fei.github.io/BIOSTAT615-project/**

An R Shiny app that runs entirely in your browser (Shinylive and webR, hosted on GitHub Pages), so there is nothing to install. The first visit takes about 10 seconds while R and its packages download; a loading message shows in the meantime.

It has two tabs:

- **Explorer** shows why the **step size** decides whether a Metropolis-Hastings sampler works. You watch every proposal being accepted or rejected, and see the acceptance rate, ESS and estimate respond when the step size is too small, too large or about right.
- **Chain Doctor** checks your own MCMC output. Upload the draws from brms, rstanarm, cmdstanr or any other sampler, and it reports R̂, ESS and a green, yellow or red status for each parameter, says in plain language what went wrong and what to do, and links to Explorer settings that reproduce the problem and its fix.

## The Explorer

Pick a **preset**, a **step size**, a **starting point**, the number of iterations, a **burn-in** and a seed, then press **Run**. The app computes the whole chain at once and plays it back with the slider under the panels (press play, or drag to any iteration).

| Preset | Target | True mean |
|---|---|---|
| Drug trial | k successes in n patients, flat prior: p^k (1 − p)^(n − k) on (0, 1), i.e. Beta(k + 1, n − k + 1) | (k + 1)/(n + 2); 15/22 ≈ 0.682 for the default k = 14, n = 20 |
| Standard normal | N(0, 1) | 0 |
| Bimodal distribution | 0.3 N(−3, 1) + 0.7 N(3, 1) | 1.2 |

Four panels follow the **viewed iteration**:

- **Walk**: the target's true curve, the current position, and the last 50 proposals (green accepted, red rejected, fading with age). Under the plot, the latest proposal's acceptance ratio r and uniform draw u, so you can check the rule yourself: accept when u < r.
- **Trace**: the chain so far, with the burn-in shaded.
- **Histogram**: the chain after burn-in, with the true curve over it.
- **Diagnostics**: acceptance rate, ESS, the estimate next to the true mean, and the autocorrelation for lags 0 to 50.

Things to try:

- **Drug trial, step size 0.01 vs 0.25 vs 5** (default 5,000 iterations, seed 42). At 0.01 the sampler accepts 97% of proposals but crawls: ESS 9. At 5 it rejects almost everything and the trace goes flat: acceptance 2%, ESS 77. At 0.25 it mixes well: ESS about 1,000 and an estimate of 0.681 against 15/22 ≈ 0.682.
- **Bimodal distribution, step size 0.05, starting point −3.** The chain never leaves the left mode, so the estimate is −2.3 instead of 1.2, with nothing obviously broken: 99% of proposals are accepted. Step size 4 crosses between the modes.

## Chain Doctor

Pick one of the four example files, or upload your own **draws file**. From brms, rstanarm or cmdstanr:

```r
write.csv(posterior::as_draws_df(fit), "draws.csv", row.names = FALSE)
```

Any CSV with one numeric column per **parameter** works. A `.chain` column groups the draws into chains; without it the file is treated as one chain (R̂ needs at least two). Other columns starting with `.` (such as `.iteration` and `.draw`) and `lp__` are ignored.

For each parameter Chain Doctor reports the mean, SD, **R̂** (split R-hat) and **ESS**, and a **status**: the worst of three checks.

| Check | Green | Yellow | Red |
|---|---|---|---|
| R̂ | < 1.01 | 1.01 to 1.05 | > 1.05 |
| ESS | ≥ 400 | 100 to 399 | < 100 |
| Draws per chain | ≥ 500 | 200 to 499 | < 200 |

The **verdict** names the kind of failure (the chains disagree, possibly because the target has more than one mode; slow mixing; too few draws), lists what is wrong with each parameter, and says what to do once per kind of problem. Each fix has a **See it happen** link, which opens the Explorer on a setting that produces the same failure, and **See the fix**, the same setting with the fix applied.

The four example files are built with this project's own sampler (`data-raw/make_examples.R`), one per verdict: Healthy, Chains disagree, Sticky and Too short. Two draws files from real rstanarm fits are in `sample-draws/` for trying the upload (`data-raw/make_sample_draws.R` makes them).

## How this compares with existing tools

- Current tools exist that animate random-walk chain on fixed targets with a trace plot and acceptance rate, have upload draws online for R-hat, ESS and a pass/fail verdict. The Explorer shows the r and u behind every accept/reject decision; ESS, autocorrelation and the estimate against the exact answer, updating as you play; a two-mode target that gives a confidently wrong answer; rewinding to any iteration; a tested sampler.

- ShinyStan and bayesplot provide diagnostic plots and summaries for Stan fits, which assume you already know how to read R̂ and ESS. Chain Doctor explains what failed and what needs to change to fix it.

- R-hat and ESS calculators exist for uploaded draws. Chain Doctor names the kind of failure, gives a concrete fix, and reproduces both the failure and the fix in the Explorer.

## How it works

- **Sampler** (`run_chain`): random-walk Metropolis-Hastings with a Normal(0, step size) proposal. The proposal is symmetric, so r = f(x′)/f(x). Everything is compared on the log scale (accept when log u < log r) to avoid underflow; a proposal outside the target's support has r = 0 and is always rejected. After one `set.seed`, each iteration draws exactly one Normal and then one Uniform, so the same seed gives the same Run in native R and in the browser.
- **Whole chain up front**: pressing Run computes every iteration at once (about 50 ms for 20,000 in native R); the slider then plays it back, which allows rewinding.
- **Explorer ESS** (`summarise_chain`): kept iterations ÷ (−1 + 2 Σ Γ_m), with the autocorrelations paired as Γ_m = ρ_2m + ρ_2m+1 and summed up to the first pair that is not positive (Geyer's initial positive sequence), computed with an FFT so it stays fast on every playback frame.
- **Chain Doctor R̂ and ESS**: split R̂ (Gelman et al., *Bayesian Data Analysis*, 3rd ed., ch. 11). ESS is the multi-chain version from the same chapter: the half-chains' autocovariances are combined, so chains that disagree lower it, and the sum is truncated with the same Geyer code as the Explorer. Both are the basic, not rank-normalized, versions, so they are simpler than Stan's current R̂ and ESS; they match `posterior::rhat_basic()` and `posterior::ess_basic()` on the example files.
- **Base R graphics only**: in native R the four panels draw in about 10 ms per frame with base graphics against about 270 ms with ggplot2, and ggplot2 would add 13.7 MB to the first page load. The app loads only `shiny` and `bslib`.

The full design, including every decision and its reason, is in [SPEC.md](SPEC.md); the vocabulary is in [GLOSSARY.md](GLOSSARY.md); the two architecture decisions are in [docs/adr/](docs/adr/).

## Tests

The suite (testthat, in `tests/testthat/`) runs on every push; the badge at the top shows the latest result. The tests call the same R files the app runs, and check external behaviour only:

1. **Targets are right up to a constant**: every Run's log r equals the log of the exact density ratio (Beta, Normal, the 30/70 mixture).
2. **The accept/reject rule**: accepted exactly when log u < log r; r ≥ 1 always accepted; out-of-range proposals rejected with r = 0; a rejection records the current position again; no NaN anywhere.
3. **Reproducibility**: same settings and seed give an identical Run, a different seed a different one, and the random draws come in the documented order.
4. **Convergence, and failure when it should fail**: at a well-tuned step size, each preset recovers its true mean and quartiles within tolerances calibrated over 30 seeds; on the Bimodal distribution a small step size stays in one mode and gets the mean wrong.
5. **ESS is accurate**: on AR(1) chains with known ESS n(1 − φ)/(1 + φ), the ESS averaged over 20 chains is within 5% of the truth, and agrees with `coda::effectiveSize()` within 15%.

Plus edge cases for `summarise_chain` (too few kept iterations, a chain that never moves) and Chain Doctor tests: reading draws files and each error message, R̂ within 0.005 and ESS within 10% of `posterior` on all four example files, and each example file getting its expected status. `coda` and `posterior` are used by the tests only, never by the app.

The plots and the Shiny UI are checked by hand after each deployment (the checklist is in SPEC.md).

## Running it locally

In R 4.1 or later (developed and tested on R 4.5.2), from the repository root:

```r
install.packages(c("shiny", "bslib"))
shiny::runApp("app")

# Tests
install.packages(c("testthat", "coda", "posterior"))
testthat::test_dir("tests/testthat")
```

To rebuild the example files: `Rscript data-raw/make_examples.R`.

## Repository layout

```
app/
  app.R             UI and server only: collect inputs, call the functions below, draw
  R/                plain R, no Shiny code; the app and the tests load the same files
    targets.R         the three presets
    run_chain.R       the sampler
    summarise_chain.R acceptance rate, estimate, autocorrelation, ESS
    plot_*.R          one base-graphics function per panel
    read_draws.R      reading a draws file
    diagnose_chains.R split R-hat, multi-chain ESS, status
    verdict.R         the verdict and the See it happen / See the fix settings
  examples/         Chain Doctor's four example files
tests/testthat/     the test suite
data-raw/           scripts that build the example and sample draws files
sample-draws/       draws files from real rstanarm fits, for trying the upload
.github/workflows/  tests on every push; Shinylive export to GitHub Pages on main
```

## Limitations

- One chain at a time in the Explorer, one-dimensional targets only, and only the Normal random-walk proposal.
- Chain Doctor's R̂ and ESS are the basic versions, not Stan's rank-normalized ones, and it reads at most 50 parameters from a file.

## License

This project's code and files are released under the [MIT License](LICENSE).

No third-party code is copied into this repository. The app uses these packages as dependencies, under their own licenses:

| Package | Used by | License |
|---|---|---|
| [shiny](https://cran.r-project.org/package=shiny) | the app | GPL-3 |
| [bslib](https://cran.r-project.org/package=bslib) | the app | MIT |
| [shinylive](https://cran.r-project.org/package=shinylive) | the deployment workflow | MIT |
| [testthat](https://cran.r-project.org/package=testthat) | the tests | MIT |
| [coda](https://cran.r-project.org/package=coda) | the tests | GPL (≥ 2) |
| [posterior](https://cran.r-project.org/package=posterior) | the tests | BSD-3-Clause |
| [rstanarm](https://cran.r-project.org/package=rstanarm) | `data-raw/make_sample_draws.R` only | GPL (≥ 3) |

The deployed app runs in [webR](https://docs.r-wasm.org/webr/latest/), R compiled to WebAssembly, and loads shiny and bslib unmodified, each under its own license.

The files in `sample-draws/` are rstanarm fits to R's built-in `mtcars` data (Henderson and Velleman, 1981, "Building multiple regression models interactively", *Biometrics* 37: 391–411; data from *Motor Trend*, 1974).
