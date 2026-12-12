# Metropolis-Hastings Explorer: first deployment.
# One preset (Drug trial, k = 14, n = 20) playing back, plus the readout used
# for the seed-42 check against native R. Shiny auto-sources app/R/*.R
# (targets, run_chain, summarise_chain), the same files the tests load.

library(shiny)
library(bslib)

drug_trial_k <- 14
drug_trial_n <- 20
default_start <- 0.5

ui <- page_sidebar(
  title = "Metropolis-Hastings Explorer",
  sidebar = sidebar(
    numericInput("step_size", "Step size", value = 0.1, min = 0.01, max = 5, step = 0.01),
    numericInput("iterations", "Iterations", value = 5000, min = 10, max = 20000, step = 10),
    numericInput("seed", "Seed", value = 42, step = 1),
    actionButton("run", "Run", class = "btn-primary")
  ),
  card(
    card_header("Trace"),
    plotOutput("trace_plot", height = "320px")
  ),
  sliderInput("viewed_iteration", "Iteration", min = 1, max = 5000, value = 1,
              step = 34, width = "100%",
              animate = animationOptions(interval = 200)),
  card(
    card_header("Seed check"),
    verbatimTextOutput("seed_check")
  )
)

server <- function(input, output, session) {
  run <- eventReactive(input$run, {
    run_chain("Drug trial", k = drug_trial_k, n = drug_trial_n,
              step_size = input$step_size, start = default_start,
              iterations = input$iterations, seed = input$seed)
  }, ignoreNULL = FALSE)

  burn_in <- reactive(round(0.1 * nrow(run())))

  # After each Run, playback starts paused at iteration 1.
  observeEvent(run(), {
    iterations <- nrow(run())
    updateSliderInput(session, "viewed_iteration", min = 1, max = iterations,
                      value = 1, step = max(1, ceiling(iterations / 150)))
  })

  output$trace_plot <- renderPlot({
    chain <- run()$position
    viewed <- min(input$viewed_iteration, length(chain))
    plot(NA, xlim = c(1, length(chain)), ylim = c(0, 1),
         xlab = "Iteration", ylab = "Position")
    rect(0, -1, burn_in(), 2, col = "grey92", border = NA)
    lines(seq_len(viewed), chain[seq_len(viewed)])
  })

  output$seed_check <- renderText({
    chain <- run()$position
    summary <- summarise_chain(chain, burn_in = burn_in())
    paste0(
      "Seed ", attr(run(), "seed"), ", step size ", attr(run(), "step_size"),
      ", ", length(chain), " iterations\n",
      "First five positions: ", paste(format(chain[1:5], digits = 7), collapse = " "), "\n",
      "Estimate (burn-in ", burn_in(), "): ", format(summary$estimate, digits = 7)
    )
  })
}

shinyApp(ui, server)
