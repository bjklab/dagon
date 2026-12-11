# ------------------------------------------------------------------------------
# Function 6: Write an R Markdown report for a DAG
# ------------------------------------------------------------------------------
#' Generate an R Markdown Report from a DAG
#'
#' Writes an R Markdown (`.Rmd`) report that works through a DAG with each
#' *dagon* function, following the package's vignettes: it draws the DAG with
#' [plot_dag_custom()], lists its paths with [dag_paths_table()], simulates
#' data with [dag_to_sim_script()] (using the path coefficients, binary nodes
#' and outcome type you supply), works out the true total effect of the
#' exposure on the outcome, and estimates it by regression, by G-computation with
#' [emit_gcomputation_script()], by inverse probability weighting with
#' [emit_ipw_script()], and, if *brms* is installed when the report is
#' rendered, by Bayesian G-computation. A final table compares each estimate
#' with the true effect.
#'
#' By default the exposure is simulated as binary (so that inverse probability
#' weighting applies) and all other variables as continuous. Every effect is
#' the contrast between setting the exposure to 1 and to 0 for everyone: a
#' difference in means for a continuous outcome, a risk difference for a
#' binary outcome, or a difference in mean counts for a count (Poisson)
#' outcome. When the outcome and every other variable the exposure
#' affects are continuous, the true total effect is the sum, over every
#' directed path from the exposure to the outcome, of the product of the path
#' coefficients along it. Otherwise (a binary or count outcome, or a
#' binary or count variable downstream of the exposure), the report works it out by simulating the DAG
#' twice, with the exposure set to 1 and then to 0 for a million units.
#'
#' A binary outcome is analysed with logistic models, G-computation and IPW
#' estimates on the risk-difference scale, and a Bernoulli *brms* model.
#' A count outcome is analysed with Poisson models (log link), with every
#' estimate given as a difference in mean counts. Inverse probability
#' weighting needs a binary exposure, so with a continuous or count exposure
#' that section is left out.
#'
#' Path effects on a count multiply, so the default coefficient of 1 gives
#' large counts, and an error if they are too large to model; see the section
#' on count variables in [dag_to_sim_script()].
#'
#' The report is written, not rendered. Render it with
#' `rmarkdown::render()`, or open it in RStudio and knit it. When it is
#' rendered, two folders are made next to it:
#'
#' * `<report name>_brms-fits`, with the *brms* fits, which are reloaded on
#'   later renders (see the vignettes).
#' * `<report name>_plots-tables`, with every plot as png and pdf (named after
#'   its chunk, e.g. `dag-plot-1.png`, `brms-plot-1.pdf`, `summary-dag-true-1.png`)
#'   and the *gt* path tables as png and pdf, saved with [save_gt_table()]
#'   (`paths-table.png`, `paths-adjusted-table.pdf`, ...). Saving the tables
#'   needs the *webshot2*
#'   package and Chrome; without them, the tables are shown in the report but
#'   not saved, with a note. (rmarkdown deletes a folder named
#'   `<report name>_files` after rendering, so that name is not used.)
#'
#' @param dag A `dagitty` object, or a character string specifying a DAG in
#'   dagitty syntax. Node positions (`pos="x,y"`) in the DAG are used when it
#'   is drawn.
#' @param coefficients Optional named list (or named numeric vector) of path
#'   coefficients, passed to [dag_to_sim_script()]. Each name is either
#'   `b_<parent>_<child>` (e.g. `b_X_Y`) or `"<parent> -> <child>"` (e.g.
#'   `"X -> Y"`). Paths not listed have a coefficient of 1. If `NULL` (the
#'   default), every path coefficient is 1.
#' @param report_filename Path of the `.Rmd` file to write. The default,
#'   `"dag_<date>_<time>.Rmd"` from [Sys.time()], writes to the working
#'   directory. A path with a directory part (e.g. `"reports/my_dag.Rmd"`)
#'   writes to that directory, relative to the working directory unless the
#'   path is absolute; the directory is created if it does not exist.
#' @param exposure Character string naming the exposure. If `NULL`, the
#'   variable marked `[exposure]` in the DAG is used.
#' @param outcome Character string naming the outcome. If `NULL`, the variable
#'   marked `[outcome]` in the DAG is used.
#' @param binary_nodes Character vector of the variables to simulate as
#'   binary, passed to [dag_to_sim_script()]. If `NULL` (the default), only
#'   the exposure is binary (unless it is in `poisson_nodes`). Use `character(0)` for no binary variables. An
#'   outcome listed here is simulated, and analysed, as binary.
#' @param outcome_type One of `"continuous"` (the default), `"binary"` or
#'   `"poisson"` (a count): how the outcome is simulated, passed to [dag_to_sim_script()]. A report
#'   analyses one outcome, so `"both"` is not accepted; write one report for
#'   each outcome type instead.
#' @param n Sample size for the simulated data (default: 2000).
#' @param seed Random seed for the simulated data (default: 16).
#' @param include_brms Logical. If `TRUE` (the default), the report includes
#'   the Bayesian (*brms*) section, which runs when the report is rendered if
#'   *brms* is installed. If `FALSE`, that section is left out.
#' @param brms_backend The Stan backend *brms* uses to fit the models in the
#'   Bayesian section, passed to [brms::brm()] as `backend`: `"cmdstanr"` (the
#'   default), `"stanli"` (which needs *brms* 2.24.0 or later) or `"rstan"`.
#'   The chosen backend's package must be installed when the report is
#'   rendered (for `"cmdstanr"`, CmdStan too); if it is not, the Bayesian
#'   section is skipped with a note. Ignored when `include_brms = FALSE`.
#' @param overwrite Logical. If `FALSE` (the default), an existing file at
#'   `report_filename` is not overwritten, and an error is given instead.
#' @param poisson_nodes Character vector of the variables to simulate as
#'   counts, passed to [dag_to_sim_script()]. An outcome listed here is
#'   simulated, and analysed, as a count. None by default.
#'
#' @return The path of the written report, invisibly.
#'
#' @references
#' Bendixen T, Purzycki BG (2026). *The Data Analyst's Guide to Cause and
#' Effect*, 1st edition. Sage.
#' Companion website: <https://theissbendixen.com/dag-book/>
#'
#' @examples
#' dag <- dagitty::dagitty('dag {
#'   X [exposure, pos="0,0"]
#'   Z [pos="1,1"]
#'   Y [outcome, pos="2,0"]
#'
#'   Z -> X
#'   Z -> Y
#'   X -> Y
#' }')
#'
#' # Write a report to a temporary directory, with user-supplied coefficients
#' path <- dag_to_report(dag,
#'                       coefficients = list(b_X_Y = 0.5, "Z -> X" = 2),
#'                       report_filename = file.path(tempdir(), "confounder.Rmd"))
#' cat(readLines(path, n = 20), sep = "\n")
#'
#' # A binary outcome, and a binary confounder as well as a binary exposure
#' path2 <- dag_to_report(dag, binary_nodes = c("X", "Z"),
#'                        outcome_type = "binary",
#'                        report_filename = file.path(tempdir(), "binary.Rmd"))
#'
#' # A count outcome, with smaller coefficients to keep the counts realistic
#' path3 <- dag_to_report(dag, outcome_type = "poisson",
#'                        coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.3),
#'                        report_filename = file.path(tempdir(), "count.Rmd"))
#'
#' \dontrun{
#' # Default file name, dag_<date>_<time>.Rmd, in the working directory
#' dag_to_report(dag)
#'
#' # In a subdirectory of the working directory (created if needed)
#' dag_to_report(dag, report_filename = "reports/confounder.Rmd")
#'
#' # Render the report to HTML
#' rmarkdown::render("reports/confounder.Rmd")
#' }
#'
#' @export
dag_to_report <- function(dag,
                          coefficients = NULL,
                          report_filename = paste0(
                            "dag_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".Rmd"),
                          exposure = NULL,
                          outcome = NULL,
                          binary_nodes = NULL,
                          outcome_type = c("continuous", "binary", "poisson"),
                          n = 2000,
                          seed = 16,
                          include_brms = TRUE,
                          brms_backend = c("cmdstanr", "stanli", "rstan"),
                          overwrite = FALSE,
                          poisson_nodes = character(0)) {

  dag <- as_dagitty(dag)

  is_name <- function(x) is.character(x) && length(x) == 1 && !is.na(x) && nzchar(x)
  if (!is_name(report_filename)) {
    stop("`report_filename` must be a single character string.", call. = FALSE)
  }
  if (!grepl("\\.rmd$", report_filename, ignore.case = TRUE)) {
    stop("`report_filename` must end in `.Rmd`.", call. = FALSE)
  }
  is_flag <- function(x) is.logical(x) && length(x) == 1 && !is.na(x)
  if (!is_flag(overwrite)) {
    stop("`overwrite` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is_flag(include_brms)) {
    stop("`include_brms` must be TRUE or FALSE.", call. = FALSE)
  }
  brms_backend <- match.arg(brms_backend)

  # Resolve the exposure and outcome, and record them in the DAG itself so the
  # report's DAG carries them for every package function
  if (is.null(exposure)) exposure <- dagitty::exposures(dag)[1]
  if (is.null(outcome))  outcome  <- dagitty::outcomes(dag)[1]
  if (!is_name(exposure)) {
    stop("Please specify `exposure` or declare it in the DAG.", call. = FALSE)
  }
  if (!is_name(outcome)) {
    stop("Please specify `outcome` or declare it in the DAG.", call. = FALSE)
  }
  missing_vars <- setdiff(c(exposure, outcome), names(dag))
  if (length(missing_vars) > 0) {
    stop("Not found in DAG: ", paste(missing_vars, collapse = ", "), call. = FALSE)
  }
  if (exposure %in% dagitty::latents(dag) || outcome %in% dagitty::latents(dag)) {
    stop("The exposure and outcome must be observed, not `[latent]`.", call. = FALSE)
  }
  dagitty::exposures(dag) <- exposure
  dagitty::outcomes(dag)  <- outcome

  if (!is.character(poisson_nodes) || anyNA(poisson_nodes)) {
    stop("`poisson_nodes` must be a character vector.", call. = FALSE)
  }
  poisson_nodes <- unique(poisson_nodes)
  if (is.null(binary_nodes)) binary_nodes <- setdiff(exposure, poisson_nodes)
  if (!is.character(binary_nodes) || anyNA(binary_nodes)) {
    stop("`binary_nodes` must be a character vector, or `NULL` for a binary ",
         "exposure only.", call. = FALSE)
  }
  binary_nodes <- unique(binary_nodes)
  if (identical(outcome_type, "both")) {
    stop("`outcome_type = \"both\"` is not supported: a report analyses one ",
         "outcome. Use \"continuous\", \"binary\" or \"poisson\", or write one ",
         "report for each.", call. = FALSE)
  }
  outcome_type <- match.arg(outcome_type)

  # Check the simulation settings and coefficients now, so mistakes are caught
  # before the report is written rather than when it is rendered
  sim_code <- dag_to_sim_script(dag, n = n, seed = seed, binary_nodes = binary_nodes,
                                outcome_type = outcome_type,
                                coefficients = coefficients,
                                poisson_nodes = poisson_nodes)
  check_count_size(sim_code, unique(c(poisson_nodes,
                                      if (outcome_type == "poisson") outcome)))

  # How the exposure and outcome are simulated decides how they are analysed.
  # An outcome in `binary_nodes` or `poisson_nodes` is simulated as that type
  # when `outcome_type` is "continuous" (see dag_to_sim_script()).
  node_type <- function(node) {
    if (node %in% binary_nodes) "binary" else if (node %in% poisson_nodes) "poisson" else "continuous"
  }
  exposure_type <- node_type(exposure)
  analysis_type <- if (outcome_type == "continuous") node_type(outcome) else outcome_type
  downstream <- setdiff(dagitty::descendants(dag, exposure), exposure)
  linear_effect <- analysis_type == "continuous" &&
    !any(downstream %in% c(binary_nodes, poisson_nodes))

  if (file.exists(report_filename) && !overwrite) {
    stop("`report_filename` already exists: ", report_filename,
         ". Use `overwrite = TRUE` to replace it.", call. = FALSE)
  }
  report_dir <- dirname(report_filename)
  if (!dir.exists(report_dir)) {
    dir.create(report_dir, recursive = TRUE)
  }

  # Is the effect identifiable by adjustment?
  adj_sets <- dagitty::adjustmentSets(dag, exposure = exposure, outcome = outcome,
                                      type = "minimal")
  identifiable <- length(adj_sets) > 0

  stem <- sub("\\.rmd$", "", basename(report_filename), ignore.case = TRUE)
  lines <- report_lines(
    dag_text     = as.character(dag),
    coef_text    = coefficients_code(coefficients),
    binary_text  = paste(deparse(binary_nodes), collapse = ""),
    poisson_text = paste(deparse(poisson_nodes), collapse = ""),
    outcome_type = outcome_type,
    exposure_type = exposure_type,
    analysis_type = analysis_type,
    linear_effect   = linear_effect,
    exposure     = exposure,
    outcome      = outcome,
    n            = n,
    seed         = seed,
    identifiable = identifiable,
    has_latent   = length(dagitty::latents(dag)) > 0,
    fits_dir     = paste0(stem, "_brms-fits"),
    outputs_dir  = paste0(stem, "_plots-tables"),
    include_brms = include_brms,
    brms_backend = brms_backend,
    created      = format(Sys.time(), "%Y-%m-%d %H:%M")
  )
  writeLines(lines, report_filename)

  message("Report written to ", report_filename, ". Render it with ",
          "rmarkdown::render(\"", report_filename, "\").")
  invisible(report_filename)
}


# Stop if the simulated counts are too large to be stored as integers, which
# the report's models need. Runs the simulation script, leaving the session's
# random number stream as it was.
check_count_size <- function(sim_code, count_nodes) {
  if (length(count_nodes) == 0) return(invisible(NULL))
  old_seed <- get0(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit(if (is.null(old_seed)) {
    rm(".Random.seed", envir = globalenv())
  } else {
    assign(".Random.seed", old_seed, envir = globalenv())
  })
  env <- new.env()
  suppressWarnings(eval(parse(text = sim_code), envir = env))
  too_large <- vapply(env$d[intersect(count_nodes, names(env$d))], function(x) {
    anyNA(x) || max(x) > .Machine$integer.max
  }, logical(1))
  if (any(too_large)) {
    stop("The simulated counts are too large to analyse, for: ",
         paste(names(too_large)[too_large], collapse = ", "),
         ". Effects on a count multiply, so set smaller `coefficients` on the ",
         "paths that lead to it.", call. = FALSE)
  }
  invisible(NULL)
}


# Write a coefficients argument as R code for the report
coefficients_code <- function(coefficients) {
  if (is.null(coefficients) || length(coefficients) == 0) {
    return("coefficients <- NULL  # every path coefficient is 1")
  }
  code <- paste(deparse(as.list(coefficients), width.cutoff = 60), collapse = "\n")
  paste0("coefficients <- ", code)
}


# Quote DAG text as an R string literal: a raw string when possible, so the
# DAG reads as written
dag_string_code <- function(dag_text) {
  if (!grepl(")\"", dag_text, fixed = TRUE)) {
    paste0("r\"(", dag_text, ")\"")
  } else {
    deparse(dag_text)
  }
}


# The text of the report, one element per line
report_lines <- function(dag_text, coef_text, binary_text, poisson_text,
                         outcome_type, exposure_type, analysis_type,
                         linear_effect,
                         exposure, outcome, n, seed, identifiable, has_latent,
                         fits_dir, outputs_dir, include_brms, brms_backend,
                         created) {

  chunk <- function(label, code, options = "") {
    c(sprintf("```{r %s%s}", label, options), code, "```", "")
  }

  # `analysis_type` is how the outcome is simulated, and so analysed
  binary_exposure <- exposure_type == "binary"
  binary_outcome  <- analysis_type == "binary"
  count_outcome   <- analysis_type == "poisson"

  scale <- switch(analysis_type,
                  binary     = "risk difference",
                  poisson    = "difference in mean counts",
                  continuous = "difference in means")
  unit_change <- switch(exposure_type,
                        binary     = "",
                        poisson    = " (for a count exposure, the effect of a first unit)",
                        continuous = " (for a continuous exposure, the effect of a one-unit change from 0)")
  scale_text <- if (count_outcome) {
    c("The outcome is a count, so each effect is a **difference in mean counts**:",
      sprintf("the mean of %s when everyone has %s = 1, minus the mean when everyone", outcome, exposure),
      sprintf("has %s = 0%s.", exposure, unit_change))
  } else if (binary_outcome) {
    c(sprintf("The outcome is binary, so each effect is a **risk difference**: the"),
      sprintf("probability that %s = 1 when everyone has %s = 1, minus the", outcome, exposure),
      sprintf("probability when everyone has %s = 0.", exposure))
  } else {
    c(sprintf("The outcome is continuous, so each effect is a **difference in means**:"),
      sprintf("the mean of %s when everyone has %s = 1, minus the mean when everyone", outcome, exposure),
      sprintf("has %s = 0%s.", exposure, unit_change))
  }

  has_counts <- count_outcome || poisson_text != "character(0)"

  identifiable_text <- if (identifiable) {
    c("The adjustment set below is the first minimal adjustment set that",
      "*dagitty* finds. Adjusting for it closes every backdoor path, so the",
      "adjusted estimates should recover the true effect.")
  } else {
    c("**No valid adjustment set exists** for this DAG, usually because a",
      "latent variable confounds the exposure and the outcome. The functions",
      "below warn, and their estimates are confounded: compare them with the",
      "true effect in the final table.")
  }

  # The true effect: path products when everything the exposure affects is
  # continuous, otherwise simulating the DAG under each exposure value
  true_effect_section <- if (linear_effect) c(
    "Every variable the exposure affects is continuous, so its effect is",
    "linear: the true total effect is the sum, over every directed path from",
    "the exposure to the outcome, of the product of the coefficients along the",
    "path. The coefficients are the `b_` values the simulation script just",
    "defined.",
    "",
    chunk("true-effect", c(
      "causal_paths <- paths(dag, exposure, outcome, directed = TRUE)$paths",
      "path_effect <- function(path) {",
      "  nodes <- strsplit(path, \" -> \", fixed = TRUE)[[1]]",
      "  steps <- paste0(\"b_\", head(nodes, -1), \"_\", nodes[-1])",
      "  prod(unlist(mget(steps, inherits = TRUE)))",
      "}",
      "data.frame(path = causal_paths,",
      "           effect = vapply(causal_paths, path_effect, numeric(1)),",
      "           row.names = NULL)",
      "true_effect <- sum(vapply(causal_paths, path_effect, numeric(1)))",
      "true_effect"
    ))
  ) else c(
    "The outcome, or a variable between the exposure and the outcome, is",
    "binary or a count, so the effect is not a simple product of path",
    "coefficients. The true effect is found by simulating the DAG twice for a million units:",
    "once with the exposure set to 1 for everyone, and once set to 0. Both",
    "runs use the same seed, so they share their random noise, and the",
    "difference between them is the effect of the exposure alone. Because the",
    "effect is not linear, an outcome model that is linear in the exposure can",
    "be biased even with a valid adjustment set.",
    "",
    chunk("true-effect", c(
      "simulate_intervention <- function(value, n_units = 1e6) {",
      "  # (any warnings were shown when the data were simulated above)",
      "  code <- suppressWarnings(",
      "    dag_to_sim_script(dag, n = n_units, seed = seed,",
      "                      binary_nodes = binary_nodes,",
      "                      poisson_nodes = poisson_nodes,",
      "                      outcome_type = outcome_type,",
      "                      coefficients = coefficients))",
      "  # Set the exposure to `value` right after it is simulated, so the rest",
      "  # of the script draws the same random numbers as the other run",
      "  lines <- strsplit(code, \"\\n\", fixed = TRUE)[[1]]",
      "  i <- which(startsWith(lines, paste0(exposure, \" <- \")))[1]",
      "  lines <- append(lines, paste0(exposure, \"[] <- \", value), after = i)",
      "  env <- new.env()",
      if (has_counts) c(
        "  # rpois() uses more random numbers for some means than others, so draw",
        "  # counts from one uniform each to keep the two runs' noise the same",
        "  env$rpois <- function(n, lambda) qpois(runif(n), lambda)"),
      "  eval(parse(text = lines), envir = env)",
      "  mean(env$d[[outcome]])",
      "}",
      "true_effect <- simulate_intervention(1) - simulate_intervention(0)",
      "true_effect"
    ))
  )

  model_code <- if (binary_outcome) {
    "fit_model <- function(f) glm(f, data = d, family = binomial)"
  } else if (count_outcome) {
    "fit_model <- function(f) glm(f, data = d, family = poisson)"
  } else {
    "fit_model <- function(f) lm(f, data = d)"
  }

  ipw_section <- if (binary_exposure) c(
    "## Inverse probability weighting",
    "",
    "`emit_ipw_script()` weights each unit by the inverse probability of the",
    "exposure it received, given the adjustment set, and fits a weighted",
    "marginal structural model.",
    if (binary_outcome) c(
      "With a binary outcome its coefficient is a marginal log odds ratio, so",
      "the model's predictions are also turned into a risk difference."),
    if (count_outcome) c(
      "With a count outcome its coefficient is a marginal log rate ratio, so the",
      "script also turns the model's predictions into a difference in mean",
      "counts, `ipw_difference`."),
    "",
    chunk("ipw", c(
      sprintf("ipw_code <- emit_ipw_script(dag, outcome_type = \"%s\", n_bootstrap = 200)",
              analysis_type),
      "cat(ipw_code)",
      "eval(parse(text = ipw_code))",
      if (binary_outcome) c(
        "",
        "# The same weighted model on the risk-difference scale",
        "ipw_effect <- diff(predict(msm_fit, type = \"response\",",
        "                           newdata = setNames(data.frame(c(0, 1)), exposure)))",
        "ipw_effect"
      ) else if (count_outcome) {
        "ipw_effect <- ipw_difference"
      } else "ipw_effect <- ipw_estimate"
    ))
  ) else c(
    "## Inverse probability weighting",
    "",
    "Inverse probability weighting needs a binary exposure. The exposure is",
    sprintf("%s here, so this section is left out. Write the report with the",
            if (exposure_type == "poisson") "a count" else "continuous"),
    "exposure in `binary_nodes` to include it.",
    ""
  )

  brms_family <- switch(analysis_type,
                        binary     = ", family = brms::bernoulli()",
                        poisson    = ", family = poisson()",
                        continuous = "")
  brms_family_text <- switch(analysis_type,
                             binary     = " (Bernoulli models, with a logit link)",
                             poisson    = " (Poisson models, with a log link)",
                             continuous = "")

  c(
    "---",
    sprintf("title: \"DAG report: effect of %s on %s\"", exposure, outcome),
    sprintf("date: \"%s\"", created),
    "output:",
    "  html_document:",
    "    toc: true",
    "    # The report has no LaTeX math, so MathJax is not needed. Without it,",
    "    # pandoc 3.8 or later does not warn that --mathjax is deprecated.",
    "    mathjax: null",
    "---",
    "",
    "```{r setup, include = FALSE}",
    "knitr::opts_chunk$set(collapse = TRUE, comment = \"#>\",",
    "                      fig.width = 5, fig.height = 3.5, fig.align = \"center\")",
    "",
    "# Every plot is saved in this folder as png and pdf, named after its chunk",
    "# (the png is the one shown in the report), and so is every gt table.",
    "# (The folder cannot be <report name>_files: rmarkdown deletes that folder.)",
    sprintf("outputs_dir <- \"%s\"", outputs_dir),
    "dir.create(outputs_dir, showWarnings = FALSE)",
    "knitr::opts_chunk$set(fig.path = paste0(outputs_dir, \"/\"), dev = c(\"png\", \"pdf\"))",
    "",
    "# save_gt_table() saves gt tables as png and pdf with Chrome, which needs",
    "# the webshot2 package. Without it, tables are shown here but not saved.",
    "save_tables <- requireNamespace(\"webshot2\", quietly = TRUE)",
    "save_table <- function(table, name) {",
    "  if (save_tables) {",
    "    tryCatch(save_gt_table(table, name, dir = outputs_dir),",
    "             error = function(e) warning(\"Could not save \", name, \": \",",
    "                                         conditionMessage(e), call. = FALSE))",
    "  }",
    "  table",
    "}",
    if (include_brms) c(
      "# The Stan backend brms uses: \"cmdstanr\", \"stanli\" or \"rstan\"",
      sprintf("brms_backend <- \"%s\"", brms_backend),
      "",
      "# The Bayesian section needs brms and the backend's package (for cmdstanr,",
      "# CmdStan too; for stanli, brms 2.24.0 or later). Without them, it is",
      "# skipped with a note.",
      "brms_missing <- c(",
      "  if (!requireNamespace(\"brms\", quietly = TRUE)) \"brms is not installed\",",
      "  if (!requireNamespace(brms_backend, quietly = TRUE))",
      "    paste(\"the\", brms_backend, \"package is not installed\"),",
      "  if (brms_backend == \"cmdstanr\" && requireNamespace(\"cmdstanr\", quietly = TRUE) &&",
      "      is.null(cmdstanr::cmdstan_version(error_on_NA = FALSE)))",
      "    \"CmdStan is not installed (see cmdstanr::install_cmdstan())\",",
      "  if (brms_backend == \"stanli\" && requireNamespace(\"brms\", quietly = TRUE) &&",
      "      utils::packageVersion(\"brms\") < \"2.24.0\")",
      "    \"the stanli backend needs brms 2.24.0 or later\"",
      ")",
      "run_brms <- length(brms_missing) == 0"
    ) else c(
      "# The report was written with `include_brms = FALSE`",
      "run_brms <- FALSE"
    ),
    "```",
    "",
    "This report was written by `dagon::dag_to_report()`. It works through the",
    "DAG below with each *dagon* function: drawing the DAG, listing its paths,",
    "simulating data from it, and estimating the effect of the exposure on the",
    "outcome with frequentist and Bayesian models.",
    "",
    sprintf("Every plot is saved as png and pdf, and every *gt* table as png and pdf, in `%s/`.", outputs_dir),
    "",
    scale_text,
    "",
    chunk("packages", c("library(dagon)", "library(dagitty)", "library(ggplot2)"),
          ", message = FALSE"),
    "# 1. The DAG",
    "",
    chunk("dag", c(
      paste0("dag <- dagitty(", dag_string_code(dag_text), ")"),
      "",
      sprintf("exposure <- \"%s\"", exposure),
      sprintf("outcome  <- \"%s\"", outcome)
    )),
    "# 2. Draw the DAG",
    "",
    if (has_latent) c("Latent (unobserved) variables are drawn as circled letters.", ""),
    chunk("dag-plot", "plot_dag_custom(dag)"),
    "# 3. Open and closed paths",
    "",
    "Without adjustment, every causal path and every backdoor path that does",
    "not pass through a collider is open.",
    "",
    chunk("tables-skipped", c(
      "cat(\"The *gt* tables below are not saved as png and pdf: that needs the\",",
      "    \"webshot2 package (`install.packages(\\\"webshot2\\\")`) and Chrome.\")"
    ), ", eval = !save_tables, echo = FALSE, results = \"asis\""),
    chunk("paths", "save_table(dag_paths_table(dag), \"paths-table\")"),
    identifiable_text,
    "",
    chunk("adjustment-set", c(
      "adjustmentSets(dag, type = \"minimal\")",
      "adj_sets <- adjustmentSets(dag, type = \"minimal\")",
      "adj_vars <- if (length(adj_sets) > 0) as.character(unlist(adj_sets[[1]])) else character(0)",
      "adj_vars"
    )),
    chunk("paths-adjusted",
          "save_table(dag_paths_table(dag, adjusted = TRUE), \"paths-adjusted-table\")"),
    "# 4. Simulate data",
    "",
    "`dag_to_sim_script()` writes an R script that simulates data in topological",
    "order, with a named coefficient, `b_<parent>_<child>`, for each path. The",
    "settings are made here:",
    "",
    "- `coefficients`: `NULL` for the default of 1 on every path, or a named",
    "  list. Names are coefficient names (`b_X_Y`) or paths (`\"X -> Y\"`), and",
    "  paths not listed stay at 1.",
    "- `binary_nodes`: the variables simulated as binary, with `plogis()`.",
    "- `poisson_nodes`: the variables simulated as counts, from a Poisson",
    "  distribution with a log link. All other variables are continuous, with",
    "  Gaussian noise.",
    "- `outcome_type`: `\"continuous\"`, `\"binary\"` or `\"poisson\"` (a count). A",
    "  `\"continuous\"` outcome listed in `binary_nodes` or `poisson_nodes` is",
    "  simulated as that type instead.",
    "",
    chunk("settings", c(
      coef_text,
      paste0("binary_nodes <- ", binary_text),
      paste0("poisson_nodes <- ", poisson_text),
      sprintf("outcome_type <- \"%s\"", outcome_type),
      sprintf("seed <- %s", format(seed, scientific = FALSE))
    )),
    chunk("sim", c(
      sprintf("sim_code <- dag_to_sim_script(dag, n = %s, seed = seed,",
              format(n, scientific = FALSE)),
      "                              binary_nodes = binary_nodes,",
      "                              poisson_nodes = poisson_nodes,",
      "                              outcome_type = outcome_type,",
      "                              coefficients = coefficients)",
      "cat(sim_code)",
      "eval(parse(text = sim_code))"
    )),
    "## The true effect",
    "",
    true_effect_section,
    "# 5. Frequentist estimation",
    "",
    "## Regression",
    "",
    "The unadjusted regression includes only the exposure. The adjusted",
    "regression adds the adjustment set.",
    if (binary_outcome) c(
      "Both are logistic regressions, whose coefficients are conditional log",
      "odds ratios."),
    if (count_outcome) c(
      "Both are Poisson regressions, whose coefficients are conditional log rate",
      "ratios. A Poisson model takes the variance to equal the mean. When the",
      "outcome has causes or mediators that the model leaves out, its variance",
      "is larger, and the model's standard errors (and, below, the Bayesian",
      "intervals) are too narrow; the bootstrapped intervals allow for this."),
    "Each model's effect is put on the",
    sprintf("%s scale by predicting every unit's outcome with the", scale),
    "exposure set to 1 and to 0, and averaging the difference.",
    "",
    chunk("regression", c(
      "f_unadjusted <- reformulate(exposure, response = outcome)",
      "f_adjusted   <- reformulate(c(exposure, adj_vars), response = outcome)",
      model_code,
      "fit_unadjusted <- fit_model(f_unadjusted)",
      "fit_adjusted   <- fit_model(f_adjusted)",
      "coef(summary(fit_adjusted))",
      "",
      "standardized_effect <- function(fit) {",
      "  d1 <- d; d1[[exposure]] <- 1",
      "  d0 <- d; d0[[exposure]] <- 0",
      "  mean(predict(fit, newdata = d1, type = \"response\") -",
      "       predict(fit, newdata = d0, type = \"response\"))",
      "}",
      "c(unadjusted = standardized_effect(fit_unadjusted),",
      "  adjusted   = standardized_effect(fit_adjusted))"
    )),
    "## G-computation",
    "",
    "`emit_gcomputation_script()` fits an outcome model on the minimal",
    "adjustment set, predicts each unit's outcome with the exposure set to 1 and",
    "to 0, and averages the difference, with a bootstrapped confidence interval.",
    "",
    chunk("gcomp", c(
      sprintf("gcomp_code <- emit_gcomputation_script(dag, outcome_type = \"%s\",",
              analysis_type),
      "                                       n_bootstrap = 200)",
      "cat(gcomp_code)",
      "eval(parse(text = gcomp_code))"
    )),
    ipw_section,
    if (include_brms) c(
    "# 6. Bayesian estimation with brms",
    "",
    sprintf("The unadjusted and adjusted models are fitted with *brms*%s, with a",
            brms_family_text),
    "weakly informative `normal(0, 5)` prior on the regression coefficients,",
    "using the Stan backend set by `brms_backend` at the top of the report.",
    sprintf("Each fit is saved in `%s/` and reloaded when the report is", fits_dir),
    "rendered again, so Stan only runs again if the data, formula, prior or",
    "Stan code change.",
    "",
    chunk("brms-skipped", c(
      "cat(\"This section was skipped:\", paste(brms_missing, collapse = \"; \"))"
    ), ", eval = !run_brms, echo = FALSE, results = \"asis\""),
    chunk("brms-fit", c(
      "fit_brm <- function(formula, data, name) {",
      sprintf("  dir.create(\"%s\", showWarnings = FALSE)", fits_dir),
      sprintf("  brms::brm(formula, data = data%s,", brms_family),
      "            prior = brms::prior(normal(0, 5), class = \"b\"),",
      "            chains = 2, cores = 2, iter = 2000, seed = 16,",
      "            refresh = 0, silent = 2, backend = brms_backend,",
      sprintf("            file = file.path(\"%s\", name), file_refit = \"on_change\")", fits_dir),
      "}",
      "",
      "bfit_unadjusted <- fit_brm(f_unadjusted, d, \"unadjusted\")",
      "bfit_adjusted   <- fit_brm(f_adjusted, d, \"adjusted\")",
      "brms::fixef(bfit_adjusted)"
    ), ", eval = run_brms, message = FALSE, warning = FALSE"),
    "Bayesian G-computation predicts every outcome with the exposure set to 1",
    "and to 0, once for each posterior draw, and averages the difference. This",
    sprintf("gives a posterior distribution of the effect, as a %s.", scale),
    "",
    chunk("brms-gcomp", c(
      "posterior_ate <- function(fit, data) {",
      "  d1 <- data; d1[[exposure]] <- 1",
      "  d0 <- data; d0[[exposure]] <- 0",
      "  rowMeans(brms::posterior_epred(fit, newdata = d1) -",
      "           brms::posterior_epred(fit, newdata = d0))",
      "}",
      "",
      "ate_draws <- rbind(",
      "  data.frame(model = deparse(f_unadjusted), ate = posterior_ate(bfit_unadjusted, d)),",
      "  data.frame(model = deparse(f_adjusted), ate = posterior_ate(bfit_adjusted, d))",
      ")",
      "aggregate(ate ~ model, data = ate_draws,",
      "          FUN = function(x) round(quantile(x, c(0.025, 0.5, 0.975)), 3))"
    ), ", eval = run_brms"),
    chunk("brms-plot", c(
      "ggplot(ate_draws, aes(x = ate, colour = model)) +",
      "  geom_density(linewidth = 1, key_glyph = \"path\",",
      "               outline.type = \"upper\", trim = TRUE) +",
      "  geom_vline(xintercept = true_effect, linetype = \"dashed\") +",
      "  # Draw the formulas' variable names with subscripts and Greek letters",
      "  scale_colour_discrete(labels = function(x) parse(text = format_formula_label(x))) +",
      "  labs(x = parse(text = paste0(\"'Posterior effect of' ~ \", format_node_label(exposure),",
      sprintf("                               \" ~ 'on' ~ \", format_node_label(outcome), \" ~ '(%s)'\")),", scale),
      "       y = \"Density\", colour = NULL) +",
      "  theme_minimal() +",
      "  theme(legend.position = \"bottom\")"
    ), ", eval = run_brms, fig.width = 6"),
    "The dashed line marks the true effect.",
    ""
    ),
    if (include_brms) "# 7. Summary" else "# 6. Summary",
    "",
    sprintf("Every estimate below is a %s.", scale),
    "",
    chunk("summary", c(
      "estimates <- data.frame(",
      "  method = c(paste(\"Regression:\", deparse(f_unadjusted)),",
      "             paste(\"Regression:\", deparse(f_adjusted)),",
      "             \"G-computation\"),",
      "  estimate = c(standardized_effect(fit_unadjusted),",
      "               standardized_effect(fit_adjusted),",
      "               ate_point_estimate)",
      ")",
      if (binary_exposure) c(
        "estimates <- rbind(estimates, data.frame(",
        "  method = \"Inverse probability weighting\", estimate = ipw_effect))"),
      "if (run_brms) {",
      "  estimates <- rbind(estimates, data.frame(",
      "    method = paste(\"Bayesian G-computation:\", deparse(f_adjusted)),",
      "    estimate = median(posterior_ate(bfit_adjusted, d))))",
      "}",
      "# With an empty adjustment set, the two regressions are the same model",
      "estimates <- estimates[!duplicated(estimates$method), ]",
      "estimates$true_effect <- true_effect",
      "estimates$bias <- estimates$estimate - true_effect",
      "knitr::kable(estimates, digits = 3, row.names = FALSE)"
    )),
    if (include_brms) c(
    "## Effects drawn on the DAG",
    "",
    "Each DAG below draws an effect of the exposure on the outcome on the edges",
    "of its causal paths: blue for a positive effect, red for a negative one,",
    "and wider for a larger effect, on the same scale in all three. The first",
    "shows the true effect from the simulation, and the others the posterior",
    "medians of the unadjusted and adjusted Bayesian G-computation estimates.",
    "Grey edges are not on a causal path from the exposure to the outcome.",
    "Each is a figure of its own, saved under its chunk's name.",
    "",
    chunk("summary-dags-setup", c(
      "bayes_unadjusted <- median(posterior_ate(bfit_unadjusted, d))",
      "bayes_adjusted   <- median(posterior_ate(bfit_adjusted, d))",
      "# The widest edges show the largest of the three effects",
      "edge_max <- max(abs(c(true_effect, bayes_unadjusted, bayes_adjusted)))",
      "",
      "effect_dag <- function(effect, title, subtitle) {",
      "  plot_dag_effect(dag, effect, exposure = exposure, outcome = outcome,",
      "                  edge_max = edge_max) +",
      "    labs(title = title, subtitle = subtitle)",
      "}",
      "",
      "# Subtitles as plotmath, with the formulas' variables drawn with subscripts",
      "# and Greek letters (plotmath has no line breaks, so one line each)",
      "bayes_subtitle <- function(formula, estimate) {",
      "  parse(text = sprintf(\"'Bayesian G-computation:' ~ %s * ';' ~~ 'posterior median:' ~ '%.3f'\",",
      "                       format_formula_label(formula), estimate))",
      "}"
    ), ", eval = run_brms"),
    chunk("summary-dag-true", c(
      "effect_dag(true_effect, \"Simulated True Effect\",",
      "           sprintf(\"True effect: %.3f\", true_effect))"
    ), ", eval = run_brms, fig.width = 6, fig.height = 3.5"),
    chunk("summary-dag-unadjusted", c(
      "effect_dag(bayes_unadjusted, \"Unadjusted Bayesian Estimate\",",
      "           bayes_subtitle(f_unadjusted, bayes_unadjusted))"
    ), ", eval = run_brms, fig.width = 6, fig.height = 3.5"),
    chunk("summary-dag-adjusted", c(
      "effect_dag(bayes_adjusted, \"Adjusted Bayesian Estimate\",",
      "           bayes_subtitle(f_adjusted, bayes_adjusted))"
    ), ", eval = run_brms, fig.width = 6, fig.height = 3.5")
    )
  )
}
