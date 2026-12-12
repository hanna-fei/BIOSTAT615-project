## Project

BIOSTAT 615 final project: Metropolis-Hastings Explorer + Chain Doctor, an R Shiny app run in the browser with Shinylive and deployed to GitHub Pages.

- SPEC.md is the source of truth. Follow it exactly; where it says "must", it's a requirement. If something in the spec seems wrong or unclear, ask me instead of guessing.
- Use the terms in GLOSSARY.md in code, UI text, and commit messages.
- Work one row of the SPEC.md Milestones table at a time. Don't start the next row until I say so.
- Only `shiny` and `bslib` may be used by the app. `testthat`, `coda`, and `posterior` are for tests only. Base R graphics only, no ggplot2.
- The sampler and diagnostics are plain R functions with no Shiny code (`run_chain`, `summarise_chain`, `read_draws`, `diagnose_chains`). Tests go through these functions only.
- After any code change, run the tests and show me the result before saying a task is done.
- Deadline: everything finished by Sunday Dec 13. Prefer the simplest approach that meets the spec.

## Agent skills

### Planning

Work is planned from the Milestones table in SPEC.md. Don't use GitHub Issues or triage labels.

### Domain docs

Single-context: one `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.

