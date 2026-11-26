run_script <- function(script) {
  env <- new.env()
  eval(parse(text = script), envir = env)
  env
}

test_that("dag_to_sim_script returns a single character string", {
  s <- dag_to_sim_script("dag { X -> Y }")
  expect_type(s, "character")
  expect_length(s, 1)
  expect_match(s, "set.seed(1747)", fixed = TRUE)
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
