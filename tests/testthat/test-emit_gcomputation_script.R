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

test_that("emit_gcomputation_script returns a single character string", {
  s <- emit_gcomputation_script(confounded_dag)
  expect_type(s, "character")
  expect_length(s, 1)
  expect_match(s, "# Focal Exposure: X | Focal Outcome: Y", fixed = TRUE)
  expect_match(s, "# Adjustment Set: Z", fixed = TRUE)
  expect_match(s, "outcome_model <- lm(Y ~ X + Z, data = d)", fixed = TRUE)
  expect_match(s, "n_bootstrap <- 100", fixed = TRUE)
})

test_that("exposure and outcome are inferred from the DAG or taken from arguments", {
  s <- emit_gcomputation_script("dag { A -> B; C -> A; C -> B }",
                                exposure = "A", outcome = "B")
  expect_match(s, "lm(B ~ A + C, data = d)", fixed = TRUE)

  expect_error(emit_gcomputation_script("dag { A -> B }"), "`exposure`")
  expect_error(emit_gcomputation_script("dag { A -> B }", exposure = "A"),
               "`outcome`")
  expect_error(emit_gcomputation_script("dag { A -> B }", exposure = "A",
                                        outcome = "Q"), "Q")
})

test_that("no adjustment is reported when none is needed", {
  s <- emit_gcomputation_script("dag { X [exposure]; Y [outcome]; X -> Y }")
  expect_match(s, "# Adjustment Set: (None needed)", fixed = TRUE)
  expect_match(s, "lm(Y ~ X, data = d)", fixed = TRUE)
})

test_that("a latent confounder triggers a warning and a header note", {
  dag <- "dag { U [latent]; X [exposure]; Y [outcome]; U -> X; U -> Y; X -> Y }"
  expect_warning(s <- emit_gcomputation_script(dag), "No valid adjustment set")
  expect_match(s, "not identifiable", fixed = TRUE)
})

test_that("alternative minimal adjustment sets are listed", {
  dag <- "dag { X [exposure]; Y [outcome]; A -> B; A -> X; B -> Y; X -> Y }"
  s <- emit_gcomputation_script(dag)
  expect_match(s, "# Alternative Adjustment Set:", fixed = TRUE)
})

test_that("binary outcomes use logistic regression on the response scale", {
  s <- emit_gcomputation_script(confounded_dag, is_binary_outcome = TRUE,
                                outcome_column = "Y_bin")
  expect_match(s, "glm(Y_bin ~ X + Z, data = d, family = binomial)", fixed = TRUE)
  expect_match(s, 'type = "response"', fixed = TRUE)
})

test_that("include_bootstrap = FALSE omits the bootstrap section", {
  s <- emit_gcomputation_script(confounded_dag, include_bootstrap = FALSE)
  expect_no_match(s, "boot", fixed = TRUE)
})

test_that("generated script recovers the simulated effect (continuous outcome)", {
  env <- simulate(confounded_dag, n = 5000, seed = 1, binary_nodes = "X",
                  outcome_type = "continuous")
  run_in(emit_gcomputation_script(confounded_dag, include_bootstrap = FALSE), env)
  # true effect b_X_Y = 1
  expect_equal(env$ate_point_estimate, 1, tolerance = 0.1)
})

test_that("generated script works with outcome_type = 'both' data", {
  env <- simulate(confounded_dag, n = 2000, seed = 2, binary_nodes = "X")
  run_in(emit_gcomputation_script(confounded_dag, outcome_column = "Y_bin",
                                  is_binary_outcome = TRUE,
                                  include_bootstrap = FALSE), env)
  expect_true(env$ate_point_estimate > 0 && env$ate_point_estimate < 1)
})

test_that("generated bootstrap code runs", {
  skip_if_not_installed("boot")
  env <- simulate(confounded_dag, n = 500, seed = 3, binary_nodes = "X",
                  outcome_type = "continuous")
  run_in(emit_gcomputation_script(confounded_dag, n_bootstrap = 20), env)
  expect_s3_class(env$boot_res, "boot")
  expect_equal(env$boot_res$R, 20)
  expect_s3_class(env$boot_ci_res, "bootci")
})

test_that("invalid arguments are rejected", {
  expect_error(emit_gcomputation_script(confounded_dag, is_binary_outcome = "yes"),
               "is_binary_outcome")
  expect_error(emit_gcomputation_script(confounded_dag, include_bootstrap = NA),
               "include_bootstrap")
  expect_error(emit_gcomputation_script(confounded_dag, n_bootstrap = 0),
               "n_bootstrap")
  expect_error(emit_gcomputation_script(confounded_dag, outcome_column = 1),
               "outcome_column")
})

test_that("a count outcome gives a difference in mean counts", {
  s <- emit_gcomputation_script(confounded_dag, outcome_type = "poisson",
                                n_bootstrap = 20)
  expect_match(s, "outcome_model <- glm(Y ~ X + Z, data = d, family = poisson)", fixed = TRUE)
  expect_match(s, "model <- glm(Y ~ X + Z, data = d_boot, family = poisson)", fixed = TRUE)
  env <- simulate(confounded_dag, n = 10000, seed = 1, binary_nodes = "X",
                  outcome_type = "poisson",
                  coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.3))
  run_in(s, env)
  # With Z ~ N(0, 1): E[exp(0.3 Z)] = exp(0.3^2 / 2)
  truth <- (exp(1) - exp(0.5)) * exp(0.3^2 / 2)
  expect_lt(abs(env$ate_point_estimate - truth), 0.12)
})

test_that("outcome_type and is_binary_outcome agree", {
  expect_identical(emit_gcomputation_script(confounded_dag, outcome_type = "binary"),
                   emit_gcomputation_script(confounded_dag, is_binary_outcome = TRUE))
  expect_identical(emit_gcomputation_script(confounded_dag, outcome_type = "continuous"),
                   emit_gcomputation_script(confounded_dag))
  expect_error(emit_gcomputation_script(confounded_dag, is_binary_outcome = TRUE,
                                        outcome_type = "poisson"), "conflicts")
  expect_error(emit_gcomputation_script(confounded_dag, outcome_type = "both"),
               "outcome_type")
})
