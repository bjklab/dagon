confounded_dag <- "dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }"

simulate <- function(dag, ...) {
  env <- new.env()
  eval(parse(text = dag_to_sim_script(dag, ...)), envir = env)
  env
}

run_in <- function(script, env) {
  utils::capture.output(eval(parse(text = script), envir = env))
  env
}

test_that("emit_ipw_script returns a single character string", {
  s <- emit_ipw_script(confounded_dag)
  expect_type(s, "character")
  expect_length(s, 1)
  expect_match(s, "# Focal Exposure: X | Focal Outcome: Y", fixed = TRUE)
  expect_match(s, "# Confounders to Balance: Z", fixed = TRUE)
  expect_match(s, "glm(X ~ Z, data = d, family = binomial)", fixed = TRUE)
  expect_match(s, "lm(Y ~ X, data = d, weights = sw)", fixed = TRUE)
  expect_match(s, "n_bootstrap <- 100", fixed = TRUE)
})

test_that("stabilized and unstabilized weights are written correctly", {
  s_stab <- emit_ipw_script(confounded_dag)
  expect_match(s_stab, "glm(X ~ 1, data = d, family = binomial)", fixed = TRUE)
  expect_match(s_stab, "d$sw <- ", fixed = TRUE)

  s_unst <- emit_ipw_script(confounded_dag, stabilized = FALSE)
  expect_no_match(s_unst, "X ~ 1", fixed = TRUE)
  expect_match(s_unst, "d$w <- with(d, ifelse(X == 1, 1 / pX, 1 / (1 - pX)))",
               fixed = TRUE)
  expect_match(s_unst, "weights = w)", fixed = TRUE)
})

test_that("exposure and outcome are inferred from the DAG or taken from arguments", {
  s <- emit_ipw_script("dag { A -> B; C -> A; C -> B }",
                       exposure = "A", outcome = "B")
  expect_match(s, "glm(A ~ C, data = d, family = binomial)", fixed = TRUE)

  expect_error(emit_ipw_script("dag { A -> B }"), "`exposure`")
  expect_error(emit_ipw_script("dag { A -> B }", exposure = "A"), "`outcome`")
})

test_that("an intercept-only treatment model is used when no adjustment is needed", {
  s <- emit_ipw_script("dag { X [exposure]; Y [outcome]; X -> Y }")
  expect_match(s, "# Confounders to Balance: (None needed)", fixed = TRUE)
  expect_match(s, "treatment_model <- glm(X ~ 1, data = d", fixed = TRUE)
})

test_that("a latent confounder triggers a warning and a header note", {
  dag <- "dag { U [latent]; X [exposure]; Y [outcome]; U -> X; U -> Y; X -> Y }"
  expect_warning(s <- emit_ipw_script(dag), "No valid adjustment set")
  expect_match(s, "not identifiable", fixed = TRUE)
})

test_that("binary outcomes use a quasibinomial MSM", {
  s <- emit_ipw_script(confounded_dag, is_binary_outcome = TRUE,
                       outcome_column = "Y_bin")
  expect_match(s, "glm(Y_bin ~ X, data = d, weights = sw, family = quasibinomial)",
               fixed = TRUE)
  expect_match(s, "log odds ratio", fixed = TRUE)
})

test_that("include_bootstrap = FALSE omits the bootstrap section", {
  s <- emit_ipw_script(confounded_dag, include_bootstrap = FALSE)
  expect_no_match(s, "boot", fixed = TRUE)
})

test_that("generated script recovers the simulated effect (both weight types)", {
  env <- simulate(confounded_dag, n = 5000, seed = 1, binary_nodes = "X",
                  outcome_type = "continuous")
  # true effect b_X_Y = 1
  run_in(emit_ipw_script(confounded_dag, include_bootstrap = FALSE), env)
  expect_equal(env$ipw_estimate, 1, tolerance = 0.1)
  expect_true(all(env$d$sw > 0))

  run_in(emit_ipw_script(confounded_dag, stabilized = FALSE,
                         include_bootstrap = FALSE), env)
  expect_equal(env$ipw_estimate, 1, tolerance = 0.1)
  expect_true(all(env$d$w >= 1))
})

test_that("generated script works with outcome_type = 'both' data", {
  env <- simulate(confounded_dag, n = 2000, seed = 2, binary_nodes = "X")
  run_in(emit_ipw_script(confounded_dag, outcome_column = "Y_bin",
                         is_binary_outcome = TRUE, include_bootstrap = FALSE), env)
  # positive effect on the log odds scale
  expect_true(env$ipw_estimate > 0)
})

test_that("generated bootstrap code runs", {
  skip_if_not_installed("boot")
  env <- simulate(confounded_dag, n = 500, seed = 3, binary_nodes = "X",
                  outcome_type = "continuous")
  run_in(emit_ipw_script(confounded_dag, n_bootstrap = 20), env)
  expect_s3_class(env$boot_res, "boot")
  expect_equal(env$boot_res$R, 20)
  expect_s3_class(env$boot_ci_res, "bootci")
})

test_that("invalid arguments are rejected", {
  expect_error(emit_ipw_script(confounded_dag, stabilized = "yes"), "stabilized")
  expect_error(emit_ipw_script(confounded_dag, is_binary_outcome = NA),
               "is_binary_outcome")
  expect_error(emit_ipw_script(confounded_dag, n_bootstrap = 1.5), "n_bootstrap")
})

test_that("a count outcome gives a log rate ratio and a difference in mean counts", {
  s <- emit_ipw_script(confounded_dag, outcome_type = "poisson", n_bootstrap = 20)
  expect_match(s, "weights = sw, family = quasipoisson)", fixed = TRUE)
  expect_match(s, "marginal log rate ratio", fixed = TRUE)
  env <- simulate(confounded_dag, n = 10000, seed = 1, binary_nodes = "X",
                  outcome_type = "poisson",
                  coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.3))
  expect_no_warning(run_in(s, env))
  truth <- (exp(1) - exp(0.5)) * exp(0.3^2 / 2)
  expect_lt(abs(env$ipw_estimate - 0.5), 0.06)
  expect_lt(abs(env$ipw_difference - truth), 0.15)

  expect_identical(emit_ipw_script(confounded_dag, outcome_type = "binary"),
                   emit_ipw_script(confounded_dag, is_binary_outcome = TRUE))
})
