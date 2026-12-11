confounder_dag <- 'dag {
  X [exposure, pos="0,0"]
  Z [pos="1,1"]
  Y [outcome, pos="2,0"]
  Z -> X
  Z -> Y
  X -> Y
}'

test_that("dag_to_report writes an Rmd file and returns its path", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  expect_message(out <- dag_to_report(confounder_dag, report_filename = path),
                 "Report written to")
  expect_identical(out, path)
  expect_true(file.exists(path))
  rmd <- readLines(path)
  expect_identical(rmd[1], "---")
  expect_true(any(grepl("title: \"DAG report: effect of X on Y\"", rmd, fixed = TRUE)))
  # Every package function is used
  for (fn in c("plot_dag_custom(", "dag_paths_table(", "dag_to_sim_script(",
               "emit_gcomputation_script(", "emit_ipw_script(", "brms::brm(")) {
    expect_true(any(grepl(fn, rmd, fixed = TRUE)), info = fn)
  }
})

test_that("the default file name uses the date and time, in the working directory", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  out <- suppressMessages(dag_to_report(confounder_dag))
  expect_match(out, "^dag_[0-9]{8}_[0-9]{6}\\.Rmd$")
  expect_true(file.exists(file.path(dir, out)))
})

test_that("a directory in report_filename is created", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  out <- suppressMessages(dag_to_report(confounder_dag,
                                        report_filename = "reports/sub/my_dag.Rmd"))
  expect_true(file.exists(file.path(dir, "reports", "sub", "my_dag.Rmd")))
  rmd <- readLines(out)
  # brms fits are cached next to the report, named after it
  expect_true(any(grepl("my_dag_brms-fits", rmd, fixed = TRUE)))
})

test_that("coefficients and DAG are written into the report", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag,
                                 coefficients = list(b_X_Y = 0.5, "Z -> X" = 2),
                                 report_filename = path, n = 500, seed = 42))
  rmd <- paste(readLines(path), collapse = "\n")
  expect_match(rmd, 'coefficients <- list(b_X_Y = 0.5, "Z -> X" = 2)', fixed = TRUE)
  expect_match(rmd, "n = 500, seed = seed", fixed = TRUE)
  expect_match(rmd, "seed <- 42", fixed = TRUE)
  expect_match(rmd, 'X [exposure,pos="0.000,0.000"]', fixed = TRUE)

  path2 <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path2))
  expect_match(paste(readLines(path2), collapse = "\n"),
               "coefficients <- NULL  # every path coefficient is 1", fixed = TRUE)
})

test_that("exposure and outcome arguments are written into the DAG", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report("dag { A -> B -> C; A -> C }",
                                 exposure = "A", outcome = "C",
                                 report_filename = path))
  rmd <- readLines(path)
  expect_true(any(grepl("A [exposure", rmd, fixed = TRUE)))
  expect_true(any(grepl("C [outcome", rmd, fixed = TRUE)))
})

test_that("include_brms = FALSE leaves out the Bayesian section", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path,
                                 include_brms = FALSE))
  rmd <- readLines(path)
  expect_false(any(grepl("brms::brm(", rmd, fixed = TRUE)))
  expect_true(any(grepl("run_brms <- FALSE", rmd, fixed = TRUE)))
  expect_true(any(rmd == "# 6. Summary"))
})

test_that("invalid inputs give informative errors", {
  dir <- withr::local_tempdir()
  path <- file.path(dir, "report.Rmd")
  expect_error(dag_to_report(confounder_dag, report_filename = file.path(dir, "r.md")),
               "must end in `.Rmd`")
  expect_error(dag_to_report("dag { X -> Y }", report_filename = path),
               "specify `exposure`")
  expect_error(dag_to_report(confounder_dag, coefficients = list(b_Y_X = 1),
                             report_filename = path),
               "not matching a directed path")
  expect_error(dag_to_report("dag { U [latent]; Y [outcome]; U -> Y }",
                             exposure = "U", report_filename = path),
               "must be observed")
  expect_false(file.exists(path))

  suppressMessages(dag_to_report(confounder_dag, report_filename = path))
  expect_error(dag_to_report(confounder_dag, report_filename = path),
               "already exists")
  expect_message(dag_to_report(confounder_dag, report_filename = path,
                               overwrite = TRUE), "Report written")
})

test_that("a rendered report recovers the true effect", {
  skip_on_cran()
  skip_if_not_installed("rmarkdown")
  skip_if_not(rmarkdown::pandoc_available(), "pandoc is not available")
  skip_if_not_installed("boot")

  dir <- withr::local_tempdir()
  path <- file.path(dir, "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag,
                                 coefficients = list(b_X_Y = 0.5, "Z -> Y" = 2),
                                 report_filename = path, n = 5000,
                                 include_brms = FALSE))
  env <- new.env()
  suppressWarnings(rmarkdown::render(path, envir = env, quiet = TRUE))
  expect_true(file.exists(file.path(dir, "report.html")))
  expect_equal(env$true_effect, 0.5)
  expect_lt(abs(env$ate_point_estimate - 0.5), 0.15)
  expect_lt(abs(env$ipw_estimate - 0.5), 0.15)
  # The unadjusted estimate is confounded by Z
  expect_gt(env$estimates$bias[1], 0.5)

  # Plots are saved as png and pdf in <report name>_plots-tables
  out <- file.path(dir, "report_plots-tables")
  expect_true(all(file.exists(file.path(out, c("dag-plot-1.png", "dag-plot-1.pdf")))))
  tables <- file.path(out, c("paths-table.png", "paths-table.pdf",
                             "paths-adjusted-table.png", "paths-adjusted-table.pdf"))
  html <- gsub("[[:space:]]+", " ",
               paste(readLines(file.path(dir, "report.html")), collapse = " "))
  if (env$save_tables) {
    expect_true(all(file.exists(tables)))
  } else {
    expect_false(any(file.exists(tables)))
    expect_match(html, "tables below are not saved as png and pdf", fixed = TRUE)
  }
})

test_that("binary_nodes and outcome_type default to a binary exposure and continuous outcome", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path))
  rmd <- readLines(path)
  expect_true(any(rmd == 'binary_nodes <- "X"'))
  expect_true(any(rmd == 'outcome_type <- "continuous"'))
  expect_true(any(grepl("binary_nodes = binary_nodes,", rmd, fixed = TRUE)))
  expect_true(any(grepl("outcome_type = outcome_type,", rmd, fixed = TRUE)))
  # Linear effect: the true effect is a sum of path products
  expect_true(any(grepl("path_effect <- function", rmd, fixed = TRUE)))
  expect_false(any(grepl("simulate_intervention", rmd, fixed = TRUE)))
})

test_that("a binary outcome is analysed on the risk-difference scale", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, binary_nodes = c("X", "Z"),
                                 outcome_type = "binary", report_filename = path))
  rmd <- readLines(path)
  expect_true(any(rmd == 'binary_nodes <- c("X", "Z")'))
  expect_true(any(rmd == 'outcome_type <- "binary"'))
  expect_true(any(grepl("glm(f, data = d, family = binomial)", rmd, fixed = TRUE)))
  expect_true(any(grepl("emit_gcomputation_script(dag, outcome_type = \"binary\"", rmd, fixed = TRUE)))
  expect_true(any(grepl("emit_ipw_script(dag, outcome_type = \"binary\"", rmd, fixed = TRUE)))
  expect_true(any(grepl("family = brms::bernoulli()", rmd, fixed = TRUE)))
  expect_true(any(grepl("risk difference", rmd, fixed = TRUE)))
  # Not linear: the true effect is simulated under each exposure value
  expect_true(any(grepl("simulate_intervention(1) - simulate_intervention(0)", rmd, fixed = TRUE)))
})

test_that("an outcome listed in binary_nodes is analysed as binary", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, binary_nodes = c("X", "Y"),
                                 report_filename = path))
  rmd <- readLines(path)
  expect_true(any(grepl("family = binomial", rmd, fixed = TRUE)))
})

test_that("a continuous exposure leaves out IPW", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, binary_nodes = character(0),
                                 report_filename = path))
  rmd <- readLines(path)
  expect_true(any(rmd == "binary_nodes <- character(0)"))
  expect_false(any(grepl("emit_ipw_script(", rmd, fixed = TRUE)))
  expect_false(any(grepl("ipw_effect", rmd, fixed = TRUE)))
  expect_true(any(grepl("needs a binary exposure", rmd, fixed = TRUE)))
})

test_that("a binary variable downstream of the exposure makes the true effect simulated", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report("dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }",
                                 binary_nodes = c("X", "M"), report_filename = path))
  expect_true(any(grepl("simulate_intervention", readLines(path), fixed = TRUE)))
  # A binary confounder (not downstream of X) keeps the path-product effect
  path2 <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, binary_nodes = c("X", "Z"),
                                 report_filename = path2))
  expect_true(any(grepl("path_effect <- function", readLines(path2), fixed = TRUE)))
})

test_that("the posterior plot draws curves without transparency", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path))
  rmd <- readLines(path)
  expect_false(any(grepl("alpha", rmd, fixed = TRUE)))
  expect_false(any(grepl("fill", rmd, fixed = TRUE)))
  expect_true(any(grepl("aes(x = ate, colour = model)", rmd, fixed = TRUE)))
  expect_true(any(grepl("outline.type = \"upper\", trim = TRUE", rmd, fixed = TRUE)))
  expect_true(any(grepl("format_formula_label(x)", rmd, fixed = TRUE)))
  expect_true(any(grepl("format_node_label(exposure)", rmd, fixed = TRUE)))
  expect_true(any(grepl("plot_dag_effect(dag, effect", rmd, fixed = TRUE)))
  expect_true(any(grepl("Simulated True Effect", rmd, fixed = TRUE)))
  expect_true(any(grepl("Unadjusted Bayesian Estimate", rmd, fixed = TRUE)))
  expect_true(any(grepl("Adjusted Bayesian Estimate", rmd, fixed = TRUE)))
  # Subtitles format the formulas' variables as plotmath
  expect_true(any(grepl("format_formula_label(formula)", rmd, fixed = TRUE)))
  expect_true(any(grepl("bayes_subtitle(f_adjusted, bayes_adjusted)", rmd, fixed = TRUE)))
  # Three separate figures, each in its own chunk, not joined with patchwork
  for (label in c("summary-dag-true", "summary-dag-unadjusted", "summary-dag-adjusted")) {
    expect_true(any(startsWith(rmd, paste0("```{r ", label, ","))))
  }
  expect_false(any(grepl("patchwork", rmd, fixed = TRUE)))
})

test_that("invalid binary_nodes and outcome_type give informative errors", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  expect_error(dag_to_report(confounder_dag, outcome_type = "both",
                             report_filename = path),
               "a report analyses one outcome")
  expect_error(dag_to_report(confounder_dag, outcome_type = "count",
                             report_filename = path),
               "should be one of")
  expect_error(dag_to_report(confounder_dag, binary_nodes = 1,
                             report_filename = path),
               "`binary_nodes` must be a character vector")
  expect_warning(suppressMessages(
    dag_to_report(confounder_dag, binary_nodes = c("X", "Q"), report_filename = path)),
    "not found in DAG: Q")
})

test_that("a rendered binary-outcome report recovers the true risk difference", {
  skip_on_cran()
  skip_if_not_installed("rmarkdown")
  skip_if_not(rmarkdown::pandoc_available(), "pandoc is not available")
  skip_if_not_installed("boot")

  dir <- withr::local_tempdir()
  path <- file.path(dir, "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag,
                                 coefficients = list(b_X_Y = 1, "Z -> Y" = 1),
                                 binary_nodes = c("X", "Z"), outcome_type = "binary",
                                 report_filename = path, n = 10000,
                                 include_brms = FALSE))
  env <- new.env()
  suppressWarnings(rmarkdown::render(path, envir = env, quiet = TRUE))
  # With binary Z: E[Y | do(X = x)] = mean over Z of plogis(0.5 + x + Z)
  truth <- mean(plogis(0.5 + 1 + 0:1)) - mean(plogis(0.5 + 0 + 0:1))
  expect_equal(env$true_effect, truth, tolerance = 0.01)
  expect_lt(abs(env$ate_point_estimate - truth), 0.04)
  expect_lt(abs(env$ipw_effect - truth), 0.04)
})

test_that("brms_backend is written into the report and passed to brms::brm()", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path))
  rmd <- readLines(path)
  expect_true(any(rmd == 'brms_backend <- "cmdstanr"'))
  expect_true(any(grepl("backend = brms_backend", rmd, fixed = TRUE)))
  expect_false(any(grepl("options(brms.backend", rmd, fixed = TRUE)))

  for (b in c("stanli", "rstan")) {
    path_b <- file.path(withr::local_tempdir(), "report.Rmd")
    suppressMessages(dag_to_report(confounder_dag, brms_backend = b,
                                   report_filename = path_b))
    expect_true(any(readLines(path_b) == sprintf('brms_backend <- "%s"', b)), info = b)
  }
})

test_that("invalid brms_backend values give an error", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  expect_error(dag_to_report(confounder_dag, brms_backend = "mock",
                             report_filename = path),
               "should be one of")
  expect_false(file.exists(path))
})

test_that("brms_backend is left out when include_brms = FALSE", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, include_brms = FALSE,
                                 brms_backend = "stanli", report_filename = path))
  rmd <- readLines(path)
  expect_false(any(grepl("brms_backend", rmd, fixed = TRUE)))
})

test_that("a missing backend package skips the Bayesian section with a note", {
  skip_on_cran()
  skip_if_not_installed("rmarkdown")
  skip_if_not(rmarkdown::pandoc_available(), "pandoc is not available")
  skip_if_not_installed("boot")

  dir <- withr::local_tempdir()
  path <- file.path(dir, "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path, n = 1000))
  # Stand in for a backend whose package is not installed
  rmd <- readLines(path)
  rmd[rmd == 'brms_backend <- "cmdstanr"'] <- 'brms_backend <- "notinstalledbackend"'
  writeLines(rmd, path)

  env <- new.env()
  suppressWarnings(rmarkdown::render(path, envir = env, quiet = TRUE))
  expect_false(env$run_brms)
  # Collapse whitespace: pandoc wraps long lines in the HTML
  html <- gsub("[[:space:]]+", " ",
               paste(readLines(file.path(dir, "report.html")), collapse = " "))
  expect_match(html, "This section was skipped: the notinstalledbackend package is not installed",
               fixed = TRUE)
  expect_false(any(grepl("Bayesian", env$estimates$method)))
  expect_false(dir.exists(file.path(dir, "report_brms-fits")))
})

test_that("the report turns MathJax off", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path))
  rmd <- readLines(path)
  header <- rmd[seq_len(which(rmd == "---")[2])]
  expect_true(any(grepl("^    mathjax: null$", header)))
  expect_equal(rmarkdown::yaml_front_matter(path)$output$html_document$mathjax,
               NULL)
  expect_true("mathjax" %in% names(rmarkdown::yaml_front_matter(path)$output$html_document))
})

test_that("the summary DAG subtitles are valid plotmath", {
  bayes_subtitle <- function(formula, estimate) {
    parse(text = sprintf("'Bayesian G-computation:' ~ %s * ';' ~~ 'posterior median:' ~ '%.3f'",
                         format_formula_label(formula), estimate))
  }
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path))
  rmd <- readLines(path)
  # The helper in the report matches the one tested here
  expect_true(any(grepl(
    "'Bayesian G-computation:' ~ %s * ';' ~~ 'posterior median:' ~ '%.3f'",
    rmd, fixed = TRUE)))
  sub <- bayes_subtitle(Y_p_tp1 ~ X_p_t + mu_p, -0.25)
  expect_true(is.expression(sub))
  expect_match(paste(deparse(sub[[1]], width.cutoff = 500L), collapse = ""), "Y[p * \",\" * t + \"1\"] %~% X[p * \",\" * t] + mu[p]",
               fixed = TRUE)
  p <- ggplot2::ggplot() + ggplot2::labs(subtitle = sub)
  withr::local_pdf(NULL)  # draw on a null device, leaving no Rplots.pdf
  expect_no_error(ggplot2::ggplotGrob(p))
})

test_that("the report saves plots and gt tables in <name>_plots-tables", {
  path <- file.path(withr::local_tempdir(), "dag1_report.Rmd")
  suppressMessages(dag_to_report(confounder_dag, report_filename = path))
  rmd <- readLines(path)
  expect_true(any(rmd == 'outputs_dir <- "dag1_report_plots-tables"'))
  expect_true(any(grepl('fig.path = paste0(outputs_dir, "/"), dev = c("png", "pdf")',
                        rmd, fixed = TRUE)))
  expect_true(any(grepl('save_table(dag_paths_table(dag), "paths-table")', rmd, fixed = TRUE)))
  expect_true(any(grepl('"paths-adjusted-table")', rmd, fixed = TRUE)))
  expect_true(any(grepl("```{r dag-plot}", rmd, fixed = TRUE)))
  # Not <name>_files, which rmarkdown deletes after rendering
  expect_false(any(grepl("dag1_report_files", rmd, fixed = TRUE)))
})

test_that("a count outcome is analysed as a difference in mean counts", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  # Either way of asking for a count outcome gives the same analysis
  for (args in list(list(outcome_type = "poisson"), list(poisson_nodes = "Y"))) {
    suppressMessages(do.call(dag_to_report, c(
      list(confounder_dag, report_filename = path, overwrite = TRUE), args)))
    rmd <- readLines(path)
    has <- function(text) any(grepl(text, rmd, fixed = TRUE))
    expect_true(has("glm(f, data = d, family = poisson)"))
    expect_true(has("emit_gcomputation_script(dag, outcome_type = \"poisson\""))
    expect_true(has("emit_ipw_script(dag, outcome_type = \"poisson\""))
    expect_true(has("ipw_effect <- ipw_difference"))
    expect_true(has(", family = poisson(),"))
    expect_true(has("difference in mean counts"))
    expect_true(has("simulate_intervention(1) - simulate_intervention(0)"))
    expect_true(has("env$rpois <- "))
  }
})

test_that("count nodes other than the outcome are handled", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  # A count exposure is not also binary by default, and leaves out IPW
  suppressMessages(dag_to_report(confounder_dag, poisson_nodes = "X",
                                 report_filename = path))
  rmd <- readLines(path)
  expect_true(any(rmd == "binary_nodes <- character(0)"))
  expect_true(any(rmd == 'poisson_nodes <- "X"'))
  expect_false(any(grepl("emit_ipw_script(", rmd, fixed = TRUE)))
  expect_true(any(grepl("a count here, so this section is left out", rmd, fixed = TRUE)))
  # X itself being a count does not make its effect on Y nonlinear
  expect_true(any(grepl("path_effect <- function", rmd, fixed = TRUE)))

  # A count mediator does
  suppressMessages(dag_to_report("dag { X [exposure]; Y [outcome]; X -> M -> Y }",
                                 poisson_nodes = "M", report_filename = path,
                                 overwrite = TRUE))
  expect_true(any(grepl("simulate_intervention", readLines(path), fixed = TRUE)))

  expect_error(dag_to_report(confounder_dag, poisson_nodes = 1,
                             report_filename = path, overwrite = TRUE),
               "`poisson_nodes` must be a character vector")
})

test_that("a rendered count-outcome report recovers the true difference in means", {
  skip_on_cran()
  skip_if_not_installed("rmarkdown")
  skip_if_not(rmarkdown::pandoc_available(), "pandoc is not available")
  skip_if_not_installed("boot")

  dir <- withr::local_tempdir()
  path <- file.path(dir, "report.Rmd")
  suppressMessages(dag_to_report(confounder_dag,
                                 coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.2, b_Z_X = 0.3),
                                 poisson_nodes = "Z", outcome_type = "poisson",
                                 report_filename = path, n = 10000,
                                 include_brms = FALSE))
  env <- new.env()
  suppressWarnings(rmarkdown::render(path, envir = env, quiet = TRUE))
  # With Z ~ Poisson(1): E[exp(0.2 Z)] = exp(exp(0.2) - 1)
  truth <- (exp(1) - exp(0.5)) * exp(exp(0.2) - 1)
  expect_equal(env$true_effect, truth, tolerance = 0.01)
  expect_lt(abs(env$ate_point_estimate - truth), 0.15)
  expect_lt(abs(env$ipw_effect - truth), 0.15)
})

test_that("counts too large to model give an error before the report is written", {
  path <- file.path(withr::local_tempdir(), "report.Rmd")
  set.seed(1)
  before <- .Random.seed
  expect_error(suppressWarnings(
    dag_to_report(confounder_dag, poisson_nodes = c("X", "Z"), outcome_type = "poisson",
                  coefficients = list(b_X_Y = 3), report_filename = path)),
    "too large to analyse, for: Y")
  expect_false(file.exists(path))
  # The session's random numbers are left alone
  expect_identical(.Random.seed, before)
})
