# Metropolis-Hastings Explorer.
# The UI and server only collect inputs, call the plain R functions that
# Shiny auto-sources from app/R/ (the same files the tests load), and draw.

library(shiny)
library(bslib)

presets <- c("Drug trial", "Standard normal", "Bimodal distribution")
default_preset <- "Drug trial"
default_iterations <- 5000

# Small browser-side helpers: enable/disable the Run button, and pause
# playback (click the slider's play button only while it is playing).
browser_helpers <- tags$script(HTML("
  Shiny.addCustomMessageHandler('set-disabled', function(m) {
    document.getElementById(m.id).disabled = m.disabled;
  });
  Shiny.addCustomMessageHandler('pause-playback', function(m) {
    if ($('#' + m.id).data('animTimer')) {
      $('.slider-animate-button[data-target-id=\"' + m.id + '\"]').click();
    }
  });
"))

# The step-size slider works on log10(s); its own value labels are hidden and
# the actual step size is printed underneath instead.
step_size_css <- tags$style(HTML("
  .step-size-slider .irs-single, .step-size-slider .irs-min,
  .step-size-slider .irs-max { display: none; }
  .step-size-slider .form-group { margin-bottom: 0; }
  .run-message { color: #b02a37; }
"))

ui <- page_sidebar(
  title = "Metropolis-Hastings Explorer",
  # Not fillable: each plot keeps its own height and the page scrolls,
  # instead of every card being squeezed into the window height.
  fillable = FALSE,
  tags$head(browser_helpers, step_size_css),
  sidebar = sidebar(
    width = 280,
    selectInput("preset", "Preset", choices = presets, selected = default_preset),
    conditionalPanel(
      "input.preset == 'Drug trial'",
      layout_columns(
        numericInput("k", "Successes k", value = 14, min = 0, step = 1),
        numericInput("n", "Patients n", value = 20, min = 1, step = 1)
      )
    ),
    div(
      class = "step-size-slider",
      sliderInput("log_step_size", "Step size", min = -2, max = log10(5),
                  value = -1, step = 0.001, ticks = FALSE),
      textOutput("step_size_text")
    ),
    numericInput("start", "Starting point", value = 0.5, step = 0.1),
    numericInput("iterations", "Iterations", value = default_iterations,
                 min = 10, max = 20000, step = 10),
    numericInput("burn_in", "Burn-in", value = round(0.1 * default_iterations),
                 min = 0, step = 10),
    numericInput("seed", "Seed", value = 42, step = 1),
    actionButton("run", "Run", class = "btn-primary"),
    textOutput("run_message", container = div) |> tagAppendAttributes(class = "run-message")
  ),
  layout_columns(
    col_widths = c(6, 6, 6, 6),
    # Rows as tall as their cards, so the grid never ends above its content
    # and the playback card below never overlaps it.
    row_heights = "auto",
    fill = FALSE,
    card(card_header("Walk"), plotOutput("walk_plot", height = "260px"),
         textOutput("walk_readout")),
    card(card_header("Trace"), plotOutput("trace_plot", height = "290px")),
    card(card_header("Histogram"), plotOutput("histogram_plot", height = "290px")),
    card(card_header("Diagnostics"), uiOutput("diagnostics_text"),
         plotOutput("diagnostics_plot", height = "210px"))
  ),
  # mt-3: the panel grid has no bottom margin, so space the playback card
  # from it explicitly.
  card(
    class = "mt-3",
    sliderInput("viewed_iteration", "Iteration", min = 1,
                max = default_iterations, value = 1,
                step = ceiling(default_iterations / 150), width = "100%",
                animate = animationOptions(interval = 200))
  )
)

server <- function(input, output, session) {
  # The step size actually used, rounded to the three significant figures
  # shown under the slider.
  step_size <- reactive(signif(10^input$log_step_size, 3))
  output$step_size_text <- renderText(
    paste("s =", formatC(step_size(), digits = 3, format = "fg", flag = "#"))
  )

  # Changing the preset resets the starting point; changing iterations
  # resets the burn-in to 10% of iterations.
  observeEvent(input$preset, {
    default_start <- get_target(input$preset, input$k, input$n)$default_start
    updateNumericInput(session, "start", value = default_start)
  }, ignoreInit = TRUE)
  observeEvent(input$iterations, {
    if (is.numeric(input$iterations) && is.finite(input$iterations)) {
      updateNumericInput(session, "burn_in", value = round(0.1 * input$iterations))
    }
  }, ignoreInit = TRUE)

  # Validation: the Run button is disabled, with a message, while any setting
  # is invalid.
  problem <- reactive(validate_inputs(input$preset, input$k, input$n,
                                      input$start, input$iterations,
                                      input$burn_in, input$seed))
  observe(session$sendCustomMessage("set-disabled",
                                    list(id = "run", disabled = !is.null(problem()))))
  output$run_message <- renderText(if (is.null(problem())) "" else problem())

  # A new Run only when Run is pressed (and once at start-up, with the
  # defaults). Every other setting change waits for Run.
  run <- eventReactive(input$run, {
    req(is.null(problem()))
    is_drug_trial <- input$preset == "Drug trial"
    run_chain(input$preset,
              k = if (is_drug_trial) input$k, n = if (is_drug_trial) input$n,
              step_size = step_size(), start = input$start,
              iterations = input$iterations, seed = input$seed)
  }, ignoreNULL = FALSE)

  # After each Run, playback starts paused at iteration 1.
  observeEvent(run(), {
    iterations <- nrow(run())
    session$sendCustomMessage("pause-playback", list(id = "viewed_iteration"))
    updateSliderInput(session, "viewed_iteration", min = 1, max = iterations,
                      value = 1, step = max(1, ceiling(iterations / 150)))
  })

  # Burn-in applies to the current Run immediately, without a new Run. An
  # out-of-range value is clamped for drawing (Run is disabled meanwhile).
  burn_in <- reactive({
    value <- input$burn_in
    if (!is.numeric(value) || !is.finite(value)) value <- 0
    min(max(0, floor(value)), nrow(run()) - 1)
  })

  viewed <- reactive(min(max(1, input$viewed_iteration), nrow(run())))

  summary <- reactive(summarise_chain(run()$position, burn_in(), viewed()))

  output$walk_plot <- renderPlot(plot_walk(run(), viewed()))
  output$walk_readout <- renderText(walk_readout(run(), viewed()))
  output$trace_plot <- renderPlot(plot_trace(run(), burn_in(), viewed()))
  output$histogram_plot <- renderPlot(plot_histogram(run(), burn_in(), viewed()))
  output$diagnostics_text <- renderUI({
    lapply(diagnostics_lines(summary(), target_of_run(run())), div)
  })
  output$diagnostics_plot <- renderPlot(plot_diagnostics(summary()))
}

shinyApp(ui, server)
