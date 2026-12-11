run_script <- function(script) {
  env <- new.env()
  eval(parse(text = script), envir = env)
  env
}

test_that("dag_to_sim_script returns a single character string", {
  s <- dag_to_sim_script("dag { X -> Y }")
  expect_type(s, "character")
  expect_length(s, 1)
  expect_match(s, "set.seed(16)", fixed = TRUE)
  expect_match(s, "n <- 1e+04", fixed = TRUE)
  expect_match(s, "b_X_Y <- 1.0", fixed = TRUE)
})

test_that("generated script runs and produces the expected data frame", {
  dag <- dagitty::dagitty("dag { Z -> X -> Y; Z -> Y }")
  env <- run_script(dag_to_sim_script(dag, n = 200, seed = 1))
  expect_true(is.data.frame(env$d))
  expect_equal(nrow(env$d), 200)
  # Y is a sink node, so it is treated as the outcome (both formulations)
  expect_named(env$d, c("Z", "X", "Y_cont", "Y_bin"))
  expect_true(all(env$d$Y_bin %in% c(0, 1)))
})

test_that("variables are simulated in topological order", {
  s <- dag_to_sim_script("dag { C <- B <- A }", outcome_type = "continuous")
  pos <- vapply(c("A <- rnorm", "B <- A", "C <- B"),
                function(p) regexpr(p, s, fixed = TRUE), numeric(1))
  expect_true(all(pos > 0))
  expect_true(all(diff(pos) > 0))
})

test_that("outcome_type controls outcome formulation", {
  dag <- "dag { X -> Y }"
  env_c <- run_script(dag_to_sim_script(dag, n = 50, outcome_type = "continuous"))
  expect_named(env_c$d, c("X", "Y"))

  env_b <- run_script(dag_to_sim_script(dag, n = 50, outcome_type = "binary"))
  expect_named(env_b$d, c("X", "Y"))
  expect_true(all(env_b$d$Y %in% c(0, 1)))

  expect_error(dag_to_sim_script(dag, outcome_type = "count"))
})

test_that("explicit [outcome] markings are respected", {
  dag <- dagitty::dagitty("dag { M [outcome]; X -> M; M -> Y }")
  env <- run_script(dag_to_sim_script(dag, n = 50))
  expect_named(env$d, c("X", "M_cont", "M_bin", "Y"))
})

test_that("binary_nodes are simulated as binary", {
  dag <- "dag { Z -> X -> Y }"
  env <- run_script(dag_to_sim_script(dag, n = 100, binary_nodes = c("Z", "X"),
                                      outcome_type = "continuous"))
  expect_true(all(env$d$Z %in% c(0, 1)))
  expect_true(all(env$d$X %in% c(0, 1)))
  expect_false(all(env$d$Y %in% c(0, 1)))
})

test_that("unknown binary_nodes trigger a warning", {
  expect_warning(dag_to_sim_script("dag { X -> Y }", binary_nodes = "Q"), "Q")
})

test_that("DAGs without edges are handled", {
  s <- dag_to_sim_script("dag { A; B }", n = 10)
  expect_match(s, "No directed paths detected", fixed = TRUE)
  env <- run_script(s)
  expect_equal(dim(env$d), c(10, 2))
})

test_that("invalid arguments are rejected", {
  expect_error(dag_to_sim_script("dag { X -> Y }", n = -1), "`n`")
  expect_error(dag_to_sim_script("dag { X -> Y }", n = 2.5), "`n`")
  expect_error(dag_to_sim_script("dag { X -> Y }", seed = "a"), "`seed`")
  expect_error(dag_to_sim_script("dag { X -> Y }", binary_nodes = 1), "binary_nodes")
})

test_that("path coefficients can be set with a named list", {
  dag <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
  s <- dag_to_sim_script(dag, coefficients = list(b_X_M = 0.5, b_X_Y = -2))
  expect_match(s, "b_X_M <- 0.5", fixed = TRUE)
  expect_match(s, "b_X_Y <- -2.0", fixed = TRUE)
  # Unlisted paths keep the default of 1
  expect_match(s, "b_M_Y <- 1.0", fixed = TRUE)
})

test_that("coefficients accept path names and named numeric vectors", {
  dag <- "dag { X -> M -> Y; X -> Y }"
  s1 <- dag_to_sim_script(dag, coefficients = list("X -> M" = 0.25, "M->Y" = 3))
  expect_match(s1, "b_X_M <- 0.25", fixed = TRUE)
  expect_match(s1, "b_M_Y <- 3.0", fixed = TRUE)
  s2 <- dag_to_sim_script(dag, coefficients = c(b_X_M = 0.25, "M -> Y" = 3))
  expect_identical(s1, s2)
})

test_that("supplied coefficients are recovered from the simulated data", {
  dag <- "dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }"
  s <- dag_to_sim_script(dag, n = 20000, seed = 1, outcome_type = "continuous",
                         coefficients = list(b_X_Y = 0.5, b_Z_X = 2, b_Z_Y = -1))
  env <- run_script(s)
  fit <- stats::lm(Y ~ X + Z, data = env$d)
  expect_equal(unname(stats::coef(fit)[c("X", "Z")]), c(0.5, -1), tolerance = 0.05)
})

test_that("default and NULL coefficients give the same script", {
  dag <- "dag { X -> Y }"
  expect_identical(dag_to_sim_script(dag),
                   dag_to_sim_script(dag, coefficients = list()))
  expect_identical(dag_to_sim_script(dag),
                   dag_to_sim_script(dag, coefficients = NULL))
})

test_that("invalid coefficients give informative errors", {
  dag <- "dag { X -> M -> Y; X -> Y }"
  expect_error(dag_to_sim_script(dag, coefficients = list(b_Y_X = 1)),
               "not matching a directed path.*b_Y_X")
  expect_error(dag_to_sim_script(dag, coefficients = list(0.5)),
               "must be named")
  expect_error(dag_to_sim_script(dag, coefficients = list(b_X_Y = "a")),
               "single finite number")
  expect_error(dag_to_sim_script(dag, coefficients = list(b_X_Y = c(1, 2))),
               "single finite number")
  expect_error(dag_to_sim_script(dag, coefficients = list(b_X_Y = NA_real_)),
               "single finite number")
  expect_error(dag_to_sim_script(dag, coefficients = list(b_X_Y = 1, "X -> Y" = 2)),
               "more than one value for: b_X_Y")
  expect_error(dag_to_sim_script(dag, coefficients = "b_X_Y"),
               "named list or named numeric vector")
})

test_that("poisson_nodes and outcome_type = \"poisson\" simulate counts", {
  dag <- "dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }"
  s <- dag_to_sim_script(dag, n = 20000, binary_nodes = "X", poisson_nodes = "Z",
                         outcome_type = "poisson",
                         coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.2))
  expect_match(s, "Z <- rpois(n, lambda = 1)", fixed = TRUE)
  expect_match(s, "Y <- rpois(n, lambda = exp(0.5 + ", fixed = TRUE)
  d <- run_script(s)$d
  expect_named(d, c("Z", "X", "Y"))
  expect_true(all(d$Y >= 0 & d$Y %% 1 == 0))
  b <- coef(glm(Y ~ X + Z, data = d, family = poisson))
  expect_equal(unname(b), c(0.5, 0.5, 0.2), tolerance = 0.06)
})

test_that("an outcome in poisson_nodes is a count for the default outcome_type", {
  d <- run_script(dag_to_sim_script("dag { X -> Y }", n = 50, poisson_nodes = "Y"))$d
  expect_named(d, c("X", "Y"))
  expect_true(all(d$Y %% 1 == 0))
})

test_that("conflicting or invalid count settings give informative errors", {
  dag <- "dag { X -> Y }"
  expect_error(dag_to_sim_script(dag, poisson_nodes = 1), "poisson_nodes")
  expect_error(dag_to_sim_script(dag, binary_nodes = "X", poisson_nodes = "X"),
               "In both")
  expect_error(dag_to_sim_script(dag, outcome_type = "binary", poisson_nodes = "Y"),
               "conflicts with `poisson_nodes`")
  expect_error(dag_to_sim_script(dag, outcome_type = "poisson", binary_nodes = "Y"),
               "conflicts with `binary_nodes`")
  expect_warning(dag_to_sim_script(dag, poisson_nodes = "Q"), "not found in DAG: Q")
})

test_that("a count with a large effect on another count gives a warning", {
  dag <- "dag { X -> M -> Y }"
  expect_warning(dag_to_sim_script(dag, poisson_nodes = "M", outcome_type = "poisson"),
                 "M on Y")
  expect_no_warning(dag_to_sim_script(dag, poisson_nodes = "M", outcome_type = "poisson",
                                      coefficients = list(b_M_Y = 0.2)))
  # Negative effects cannot make the counts explode
  expect_no_warning(dag_to_sim_script(dag, poisson_nodes = "M", outcome_type = "poisson",
                                      coefficients = list(b_M_Y = -1)))
  expect_no_warning(dag_to_sim_script(dag, poisson_nodes = "M"))
  # Effects through a continuous variable count, adding up over paths, but a
  # binary variable in between is bounded
  dag2 <- "dag { X -> M -> Y; X -> Y }"
  b <- list(b_X_Y = 0.2, b_M_Y = 0.2)
  expect_warning(dag_to_sim_script(dag2, poisson_nodes = "X", outcome_type = "poisson",
                                   coefficients = b), "X on Y")
  expect_no_warning(dag_to_sim_script(dag2, poisson_nodes = "X", binary_nodes = "M",
                                      outcome_type = "poisson", coefficients = b))
})
