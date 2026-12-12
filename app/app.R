# Metropolis-Hastings Explorer and Chain Doctor.
# The UI and server only collect inputs, call the plain R functions that
# Shiny auto-sources from app/R/ (the same files the tests load), and draw.

library(shiny)
library(bslib)

presets <- c("Drug trial", "Standard normal", "Bimodal distribution")
default_preset <- "Drug trial"
default_iterations <- 5000
log_step_range <- c(-2, log10(5))

example_files <- c(
  "Healthy" = "examples/healthy.csv",
  "Chains disagree" = "examples/chains_disagree.csv",
  "Sticky" = "examples/sticky.csv",
  "Too short" = "examples/too_short.csv"
)
status_colours <- c(green = "#1a9850", yellow = "#e6a700", red = "#d73027")

# The draws file choices: the examples, then the user's upload ("upload"),
# labelled with its file name once there is one.
draws_choice_values <- c(names(example_files), "upload")
draws_choice_names <- function(uploaded_name = NULL) {
  c(names(example_files),
    if (is.null(uploaded_name)) "Your file" else paste0("Your file (", uploaded_name, ")"))
}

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

# The step-size slider works on log10(s). Its own value labels are hidden;
# the actual step size is printed underneath, with step-size labels at their
# log-scale positions (ion.rangeSlider's track is inset by half a handle).
page_css <- tags$style(HTML("
  .step-size-slider .irs-single, .step-size-slider .irs-min,
  .step-size-slider .irs-max { display: none; }
  .step-size-slider .form-group { margin-bottom: 0; }
  .step-size-ticks { position: relative; height: 1.1em; margin: 0.2rem 8px 0.4rem;
                     font-size: 0.75rem; color: #6c757d; }
  .step-size-ticks span { position: absolute; transform: translateX(-50%); }
  .run-message { color: #b02a37; }
  .status-dot { display: inline-block; width: 0.7em; height: 0.7em;
                border-radius: 50%; margin-right: 0.35em; }
  .verdict p { margin-bottom: 0.5rem; }
  .verdict h6 { margin: 0.75rem 0 0.35rem; font-weight: 600; }
  .verdict ul { margin-bottom: 0.5rem; padding-left: 1.2rem; }
  .verdict li { margin-bottom: 0.3rem; }
  .rhat { position: relative; display: inline-block; }
  .rhat-hat { position: absolute; left: 50%; top: -0.32em; transform: translateX(-50%);
              font-size: 0.85em;
              line-height: 1; pointer-events: none; }
  .doctor-notes { color: #6c757d; font-size: 0.9rem; }
"))

step_size_ticks <- function(values = c(0.01, 0.1, 1, 5)) {
  left <- (log10(values) - log_step_range[1]) / diff(log_step_range) * 100
  div(class = "step-size-ticks",
      lapply(seq_along(values), function(i) {
        span(style = sprintf("left: %.1f%%;", left[i]), format(values[i]))
      }))
}

explorer_tab <- layout_sidebar(
  fillable = FALSE,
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
      sliderInput("log_step_size", "Step size", min = log_step_range[1],
                  max = log_step_range[2], value = -1, step = 0.001, ticks = FALSE),
      step_size_ticks(),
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

chain_doctor_tab <- layout_sidebar(
  fillable = FALSE,
  sidebar = sidebar(
    width = 280,
    radioButtons("draws_choice", "Draws file", choiceNames = draws_choice_names(),
                 choiceValues = draws_choice_values, selected = "Healthy"),
    fileInput("draws_file", "Upload your draws file (CSV)", accept = ".csv"),
    p(class = "doctor-notes",
      "From brms, rstanarm or cmdstanr:", br(),
      code('write.csv(posterior::as_draws_df(fit), "draws.csv", row.names = FALSE)'))
  ),
  card(card_header("Verdict"), uiOutput("verdict")),
  card(class = "mt-3", card_header("Parameters"), uiOutput("parameter_table")),
  card(
    class = "mt-3",
    card_header("Trace by chain"),
    selectInput("trace_parameter", NULL, choices = NULL),
    plotOutput("chain_trace_plot", height = "300px")
  )
)

ui <- page_navbar(
  title = "Metropolis-Hastings Explorer",
  id = "tabs",
  fillable = FALSE,
  header = tags$head(browser_helpers, page_css),
  nav_panel("Explorer", explorer_tab),
  nav_panel("Chain Doctor", chain_doctor_tab)
)

server <- function(input, output, session) {
  # ---- Explorer -------------------------------------------------------------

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

  # ---- Chain Doctor ---------------------------------------------------------

  # The draws file being diagnosed is whichever choice is selected: one of
  # the examples, or "Your file". An upload is kept for the whole visit, so
  # the user can switch between it and the examples; uploading selects it
  # and puts the file name in its label.
  uploaded_file <- reactiveVal(NULL)
  observeEvent(input$draws_file, {
    uploaded_file(input$draws_file)
    updateRadioButtons(session, "draws_choice",
                       choiceNames = draws_choice_names(input$draws_file$name),
                       choiceValues = draws_choice_values, selected = "upload")
  })
  waiting_for_upload <- reactive(identical(input$draws_choice, "upload") && is.null(uploaded_file()))

  draws <- reactive({
    req(input$draws_choice, !waiting_for_upload())
    path <- if (input$draws_choice == "upload") uploaded_file()$datapath else
      example_files[[input$draws_choice]]
    read_draws(path)
  })
  diagnosis <- reactive({
    req(is.null(draws()$error))
    diagnose_chains(draws())
  })

  observeEvent(diagnosis(), {
    worst_first <- diagnosis()$parameter[parameter_severity(diagnosis())]
    updateSelectInput(session, "trace_parameter", choices = worst_first,
                      selected = worst_first[1])
  })

  output$verdict <- renderUI({
    if (waiting_for_upload()) {
      return(p(class = "doctor-notes", "Upload a draws file (CSV) below to see its diagnosis."))
    }
    if (!is.null(draws()$error)) {
      return(p(class = "run-message", draws()$error))
    }
    tagList(
      verdict_ui(write_verdict(diagnosis())),
      if (length(draws()$notes) > 0) {
        div(class = "doctor-notes", lapply(draws()$notes, function(note) p(with_rhat(note))))
      }
    )
  })

  output$parameter_table <- renderUI({
    req(is.null(draws()$error))
    parameter_table(diagnosis())
  })

  output$chain_trace_plot <- renderPlot({
    req(is.null(draws()$error), input$trace_parameter %in% names(draws()$draws))
    plot_chain_trace(draws()$draws[[input$trace_parameter]], draws()$chain,
                     input$trace_parameter)
  })

  # "See it happen" / "See the fix": load the Explorer settings for a problem
  # and switch to the Explorer. The user then presses Run.
  observeEvent(input$explorer_example, {
    request <- input$explorer_example
    settings <- explorer_examples[[request$problem]][[if (isTRUE(request$fix)) "fix" else "happen"]]
    updateSelectInput(session, "preset", selected = settings$preset)
    if (settings$preset == "Drug trial") {
      updateNumericInput(session, "k", value = 14)
      updateNumericInput(session, "n", value = 20)
    }
    updateSliderInput(session, "log_step_size", value = log10(settings$step_size))
    updateNumericInput(session, "start", value = settings$start)
    updateNumericInput(session, "iterations", value = settings$iterations)
    nav_select("tabs", "Explorer")
  })
}

# R-hat as people see it: an R with a hat drawn over it. (A combining
# circumflex, "R̂", lands beside the R in some fonts, so the hat is
# positioned with CSS instead.) Screen readers read "R-hat".
rhat_tag <- function() {
  # .noWS: no whitespace inside or around the spans, so "(R-hat 1.05)" does
  # not render as "( R ^ 1.05)".
  span(class = "rhat", `aria-label` = "R-hat", role = "img", title = "R-hat",
       .noWS = c("outside", "inside"),
       "R", span(class = "rhat-hat", `aria-hidden` = "true", .noWS = c("outside", "inside"), "^"))
}

# Text with every "R-hat" shown as the R-hat symbol.
with_rhat <- function(text) {
  pieces <- regmatches(text, gregexpr("R-hat", text, fixed = TRUE), invert = TRUE)[[1]]
  tagList(lapply(seq_along(pieces), function(i) {
    if (i < length(pieces)) tagList(pieces[i], rhat_tag()) else pieces[i]
  }))
}

# The verdict: one line about the whole file, then what is wrong with each
# parameter (worst first), then what to do, once per kind of problem.
verdict_ui <- function(verdict) {
  plural <- function(n, one, many) if (n == 1) one else many

  parameter_items <- lapply(verdict$parameters, function(entry) {
    tags$li(
      span(class = "status-dot", style = sprintf("background: %s;", status_colours[[entry$status]])),
      code(entry$parameter, .noWS = "after"), ": ",
      sentence_with_code(paste(entry$findings, collapse = " "))
    )
  })
  fix_items <- lapply(verdict$fixes, function(fix) {
    label <- sub(":.*$", ":", fix$text)
    tags$li(strong(label), " ", sentence_with_code(sub("^[^:]*: ", "", fix$text)),
            explorer_link(fix$problem, FALSE, "See it happen"), " · ",
            explorer_link(fix$problem, TRUE, "See the fix"))
  })

  div(
    class = "verdict",
    p(strong(sentence_with_code(verdict$overall))),
    if (length(parameter_items) > 0) tagList(
      tags$h6("By parameter"),
      tags$ul(parameter_items),
      if (verdict$hidden > 0) p(sprintf("%d more %s also %s problems; see the table.",
                                        verdict$hidden, plural(verdict$hidden, "parameter", "parameters"),
                                        plural(verdict$hidden, "has", "have"))),
      if (verdict$fine > 0) p(class = "doctor-notes",
                              sprintf("The other %d %s look fine.", verdict$fine,
                                      plural(verdict$fine, "parameter", "parameters")))
    ),
    if (length(fix_items) > 0) tagList(tags$h6("What to do"), tags$ul(fix_items))
  )
}

# One verdict sentence, with `parameter` names shown as code.
sentence_with_code <- function(sentence) {
  pieces <- strsplit(sentence, "`", fixed = TRUE)[[1]]
  tagList(lapply(seq_along(pieces), function(i) {
    if (i %% 2 == 0) code(pieces[i]) else with_rhat(pieces[i])
  }), " ")
}

# A link that loads an Explorer example for a problem.
explorer_link <- function(problem, fix, label) {
  tags$a(href = "#", label,
         onclick = sprintf(
           "Shiny.setInputValue('explorer_example', {problem: '%s', fix: %s}, {priority: 'event'}); return false;",
           problem, if (fix) "true" else "false"))
}

# The parameter table: mean, SD, R-hat, ESS, status, and for a yellow or red
# status, links to see the problem happen and to see the fix in the Explorer.
parameter_table <- function(diagnosis) {
  dash <- "—"
  rows <- lapply(parameter_severity(diagnosis), function(i) {
    row <- diagnosis[i, ]
    problem <- main_problem(row)
    tags$tr(
      tags$td(code(row$parameter)),
      tags$td(format(signif(row$mean, 3))),
      tags$td(format(signif(row$sd, 3))),
      tags$td(if (is.na(row$rhat)) dash else sprintf("%.3f", row$rhat)),
      tags$td(if (is.na(row$ess)) dash else format(round(row$ess), big.mark = ",")),
      tags$td(span(class = "status-dot",
                   style = sprintf("background: %s;", status_colours[[row$status]])),
              row$status),
      tags$td(if (!is.na(problem)) {
        tagList(explorer_link(problem, FALSE, "See it happen"), " · ",
                explorer_link(problem, TRUE, "See the fix"))
      })
    )
  })
  tags$table(
    class = "table table-sm",
    tags$thead(tags$tr(lapply(list("Parameter", "Mean", "SD", rhat_tag(), "ESS", "Status", ""),
                              tags$th))),
    tags$tbody(rows)
  )
}

shinyApp(ui, server)
