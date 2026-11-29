# ------------------------------------------------------------------------------
# Function 6: Write an R Markdown report for a DAG
# ------------------------------------------------------------------------------
#' Generate an R Markdown Report from a DAG
#'
#' Writes an R Markdown (`.Rmd`) report that works through a DAG with each
#' *dagon* function, following the package's vignettes: it draws the DAG with
#' [plot_dag_custom()], lists its paths with [dag_paths_table()], simulates
#' data with [dag_to_sim_script()] (using the path coefficients you supply),
#' works out the true total effect of the exposure on the outcome from those
#' coefficients, and estimates it by regression, by G-computation with
#' [emit_gcomputation_script()], by inverse probability weighting with
#' [emit_ipw_script()], and, if *brms* is installed when the report is
#' rendered, by Bayesian G-computation. A final table compares each estimate
#' with the true effect.
#'
#' The exposure is simulated as binary (so that inverse probability weighting
#' applies) and all other variables as continuous, so the true total effect is
#' the sum, over every directed path from the exposure to the outcome, of the
#' product of the path coefficients along it.
#'
#' The report is written, not rendered. Render it with
#' `rmarkdown::render()`, or open it in RStudio and knit it. When it is
#' rendered, the *brms* fits are saved next to it in a folder named
#' `<report name>_brms-fits` and reloaded on later renders (see the vignettes).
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
#' @param n Sample size for the simulated data (default: 2000).
#' @param seed Random seed for the simulated data (default: 1747).
#' @param include_brms Logical. If `TRUE` (the default), the report includes
#'   the Bayesian (*brms*) section, which runs when the report is rendered if
#'   *brms* is installed. If `FALSE`, that section is left out.
#' @param overwrite Logical. If `FALSE` (the default), an existing file at
#'   `report_filename` is not overwritten, and an error is given instead.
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
                          n = 2000,
                          seed = 1747,
                          include_brms = TRUE,
                          overwrite = FALSE) {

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

  # Check the simulation settings and coefficients now, so mistakes are caught
  # before the report is written rather than when it is rendered
  invisible(dag_to_sim_script(dag, n = n, seed = seed, binary_nodes = exposure,
                              outcome_type = "continuous",
                              coefficients = coefficients))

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
    exposure     = exposure,
    outcome      = outcome,
    n            = n,
    seed         = seed,
    identifiable = identifiable,
    has_latent   = length(dagitty::latents(dag)) > 0,
    fits_dir     = paste0(stem, "_brms-fits"),
    include_brms = include_brms,
    created      = format(Sys.time(), "%Y-%m-%d %H:%M")
  )
  writeLines(lines, report_filename)

  message("Report written to ", report_filename, ". Render it with ",
          "rmarkdown::render(\"", report_filename, "\").")
  invisible(report_filename)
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
report_lines <- function(dag_text, coef_text, exposure, outcome, n, seed,
                         identifiable, has_latent, fits_dir, include_brms,
                         created) {

  chunk <- function(label, code, options = "") {
    c(sprintf("```{r %s%s}", label, options), code, "```", "")
  }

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

  c(
    "---",
    sprintf("title: \"DAG report: effect of %s on %s\"", exposure, outcome),
    sprintf("date: \"%s\"", created),
    "output:",
    "  html_document:",
    "    toc: true",
    "---",
    "",
    "```{r setup, include = FALSE}",
    "knitr::opts_chunk$set(collapse = TRUE, comment = \"#>\",",
    "                      fig.width = 5, fig.height = 3.5, fig.align = \"center\")",
    if (include_brms) c(
      "# The Bayesian section needs brms (and a working Stan backend); it is",
      "# skipped when brms is not installed. cmdstanr is used when CmdStan is",
      "# installed, and rstan otherwise.",
      "run_brms <- requireNamespace(\"brms\", quietly = TRUE)"
    ) else c(
      "# The report was written with `include_brms = FALSE`",
      "run_brms <- FALSE"
    ),
    "has_cmdstan <- requireNamespace(\"cmdstanr\", quietly = TRUE) &&",
    "  !is.null(cmdstanr::cmdstan_version(error_on_NA = FALSE))",
    "options(brms.backend = if (has_cmdstan) \"cmdstanr\" else \"rstan\")",
    "```",
    "",
    "This report was written by `dagon::dag_to_report()`. It works through the",
    "DAG below with each *dagon* function: drawing the DAG, listing its paths,",
    "simulating data from it, and estimating the effect of the exposure on the",
    "outcome with frequentist and Bayesian models.",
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
    chunk("plot", "plot_dag_custom(dag)"),
    "# 3. Open and closed paths",
    "",
    "Without adjustment, every causal path and every backdoor path that does",
    "not pass through a collider is open.",
    "",
    chunk("paths", "dag_paths_table(dag)"),
    identifiable_text,
    "",
    chunk("adjustment-set", c(
      "adjustmentSets(dag, type = \"minimal\")",
      "adj_sets <- adjustmentSets(dag, type = \"minimal\")",
      "adj_vars <- if (length(adj_sets) > 0) as.character(unlist(adj_sets[[1]])) else character(0)",
      "adj_vars"
    )),
    chunk("paths-adjusted", "dag_paths_table(dag, adjusted = TRUE)"),
    "# 4. Simulate data",
    "",
    "`dag_to_sim_script()` writes an R script that simulates data in topological",
    "order, with a named coefficient, `b_<parent>_<child>`, for each path. The",
    "coefficients are set here. Leave `coefficients` as `NULL` for the default",
    "of 1 on every path, or give a named list: names are coefficient names",
    "(`b_X_Y`) or paths (`\"X -> Y\"`), and paths not listed stay at 1. The",
    "exposure is simulated as binary, and the other variables as continuous.",
    "",
    chunk("coefficients", coef_text),
    chunk("sim", c(
      sprintf("sim_code <- dag_to_sim_script(dag, n = %s, seed = %s,",
              format(n, scientific = FALSE), format(seed, scientific = FALSE)),
      "                              binary_nodes = exposure,",
      "                              outcome_type = \"continuous\",",
      "                              coefficients = coefficients)",
      "cat(sim_code)",
      "eval(parse(text = sim_code))"
    )),
    "## The true effect",
    "",
    "With a binary exposure and continuous variables elsewhere, the true total",
    "effect of the exposure on the outcome is the sum, over every directed path",
    "from the exposure to the outcome, of the product of the coefficients along",
    "the path. The coefficients are the `b_` values the simulation script just",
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
    )),
    "# 5. Frequentist estimation",
    "",
    "## Regression",
    "",
    "The unadjusted regression includes only the exposure. The adjusted",
    "regression adds the adjustment set.",
    "",
    chunk("regression", c(
      "f_unadjusted <- reformulate(exposure, response = outcome)",
      "f_adjusted   <- reformulate(c(exposure, adj_vars), response = outcome)",
      "fit_unadjusted <- lm(f_unadjusted, data = d)",
      "fit_adjusted   <- lm(f_adjusted, data = d)",
      "rbind(unadjusted = confint(fit_unadjusted)[exposure, ],",
      "      adjusted   = confint(fit_adjusted)[exposure, ])"
    )),
    "## G-computation",
    "",
    "`emit_gcomputation_script()` fits an outcome model on the minimal",
    "adjustment set, predicts each unit's outcome with the exposure set to 1 and",
    "to 0, and averages the difference, with a bootstrapped confidence interval.",
    "",
    chunk("gcomp", c(
      "gcomp_code <- emit_gcomputation_script(dag, n_bootstrap = 200)",
      "cat(gcomp_code)",
      "eval(parse(text = gcomp_code))"
    )),
    "## Inverse probability weighting",
    "",
    "`emit_ipw_script()` weights each unit by the inverse probability of the",
    "exposure it received, given the adjustment set, and fits a weighted",
    "marginal structural model.",
    "",
    chunk("ipw", c(
      "ipw_code <- emit_ipw_script(dag, n_bootstrap = 200)",
      "cat(ipw_code)",
      "eval(parse(text = ipw_code))"
    )),
    if (include_brms) c(
    "# 6. Bayesian estimation with brms",
    "",
    "The unadjusted and adjusted models are fitted with *brms*, with a weakly",
    "informative `normal(0, 5)` prior on the regression coefficients. Each fit is",
    sprintf("saved in `%s/` and reloaded when the report is rendered again,", fits_dir),
    "so Stan only runs again if the data, formula, prior or Stan code change.",
    "",
    chunk("brms-fit", c(
      "fit_brm <- function(formula, data, name) {",
      sprintf("  dir.create(\"%s\", showWarnings = FALSE)", fits_dir),
      "  brms::brm(formula, data = data,",
      "            prior = brms::prior(normal(0, 5), class = \"b\"),",
      "            chains = 2, cores = 2, iter = 2000, seed = 1747,",
      "            refresh = 0, silent = 2,",
      sprintf("            file = file.path(\"%s\", name), file_refit = \"on_change\")", fits_dir),
      "}",
      "",
      "bfit_unadjusted <- fit_brm(f_unadjusted, d, \"unadjusted\")",
      "bfit_adjusted   <- fit_brm(f_adjusted, d, \"adjusted\")",
      "brms::fixef(bfit_adjusted)"
    ), ", eval = run_brms, message = FALSE, warning = FALSE"),
    "Bayesian G-computation predicts every outcome with the exposure set to 1",
    "and to 0, once for each posterior draw, and averages the difference. This",
    "gives a posterior distribution of the average treatment effect.",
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
      "          FUN = function(x) round(quantile(x, c(0.025, 0.5, 0.975)), 2))"
    ), ", eval = run_brms"),
    chunk("brms-plot", c(
      "ggplot(ate_draws, aes(x = ate, fill = model)) +",
      "  geom_density(alpha = 0.6, colour = NA) +",
      "  geom_vline(xintercept = true_effect, linetype = \"dashed\") +",
      "  labs(x = paste(\"Posterior effect of\", exposure, \"on\", outcome),",
      "       y = \"Density\", fill = NULL) +",
      "  theme_minimal() +",
      "  theme(legend.position = \"bottom\")"
    ), ", eval = run_brms, fig.width = 6"),
    "The dashed line marks the true effect.",
    ""
    ),
    if (include_brms) "# 7. Summary" else "# 6. Summary",
    "",
    chunk("summary", c(
      "estimates <- data.frame(",
      "  method = c(paste(\"Regression:\", deparse(f_unadjusted)),",
      "             paste(\"Regression:\", deparse(f_adjusted)),",
      "             \"G-computation\",",
      "             \"Inverse probability weighting\"),",
      "  estimate = c(coef(fit_unadjusted)[[exposure]],",
      "               coef(fit_adjusted)[[exposure]],",
      "               ate_point_estimate,",
      "               ipw_estimate)",
      ")",
      "if (run_brms) {",
      "  estimates <- rbind(estimates, data.frame(",
      "    method = paste(\"Bayesian G-computation:\", deparse(f_adjusted)),",
      "    estimate = median(posterior_ate(bfit_adjusted, d))))",
      "}",
      "# With an empty adjustment set, the two regressions are the same model",
      "estimates <- estimates[!duplicated(estimates$method), ]",
      "estimates$true_effect <- true_effect",
      "estimates$bias <- estimates$estimate - true_effect",
      "knitr::kable(estimates, digits = 3)"
    ))
  )
}
