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
  expect_match(rmd, "n = 500, seed = 42", fixed = TRUE)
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
})
