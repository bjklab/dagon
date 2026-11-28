# Classic DAG structures used in the documentation examples. All simulated
# path coefficients are 1, so the true total effect of X on Y equals the
# number of directed paths from X to Y.

example_dags <- list(
  mediator  = "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }",
  mediators = "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }",
  collider  = "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }",
  m_bias    = "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
                     U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"
)
true_effects <- c(mediator = 2, mediators = 3, collider = 1, m_bias = 1)

status_of <- function(tbl) {
  d <- as.data.frame(tbl[["_data"]])
  stats::setNames(d$open, d$paths)
}

simulate <- function(dag) {
  env <- new.env()
  eval(parse(text = dag_to_sim_script(dag, n = 5000, seed = 1, binary_nodes = "X",
                                      outcome_type = "continuous")),
       envir = env)
  env
}

test_that("no example DAG needs adjustment for the total effect", {
  for (nm in names(example_dags)) {
    s <- emit_gcomputation_script(example_dags[[nm]], include_bootstrap = FALSE)
    expect_match(s, "# Adjustment Set: (None needed)", fixed = TRUE, info = nm)
    expect_match(s, "lm(Y ~ X, data = d)", fixed = TRUE, info = nm)
  }
})

test_that("G-computation and IPW recover the true total effects", {
  for (nm in names(example_dags)) {
    dag <- example_dags[[nm]]
    env <- simulate(dag)
    utils::capture.output({
      eval(parse(text = emit_gcomputation_script(dag, include_bootstrap = FALSE)),
           envir = env)
      eval(parse(text = emit_ipw_script(dag, include_bootstrap = FALSE)),
           envir = env)
    })
    expect_equal(env$ate_point_estimate, true_effects[[nm]], tolerance = 0.05,
                 info = nm)
    expect_equal(env$ipw_estimate, true_effects[[nm]], tolerance = 0.05,
                 info = nm)
  }
})

test_that("adjusting for a mediator closes the indirect path", {
  s <- status_of(dag_paths_table(example_dags$mediator, adjustment_set = "M"))
  expect_equal(s[["X -> M -> Y"]], "Closed")
  expect_equal(s[["X -> Y"]], "Open")

  s2 <- status_of(dag_paths_table(example_dags$mediators,
                                  adjustment_set = c("M1", "M2")))
  expect_equal(unname(s2[c("X -> M1 -> Y", "X -> M2 -> Y")]), c("Closed", "Closed"))
  expect_equal(s2[["X -> Y"]], "Open")
})

test_that("adjusting for a collider opens the path through it", {
  expect_equal(status_of(dag_paths_table(example_dags$collider))[["X -> C <- Y"]],
               "Closed")
  expect_equal(status_of(dag_paths_table(example_dags$collider,
                                         adjustment_set = "C"))[["X -> C <- Y"]],
               "Open")
})

test_that("adjusting for M opens the M-bias path", {
  path <- "X <- U1 -> M <- U2 -> Y"
  expect_equal(status_of(dag_paths_table(example_dags$m_bias, adjusted = TRUE))[[path]],
               "Closed")
  expect_equal(status_of(dag_paths_table(example_dags$m_bias,
                                         adjustment_set = "M"))[[path]],
               "Open")
})

test_that("the M-bias plot circles only the latent nodes", {
  p <- plot_dag_custom(example_dags$m_bias)
  k <- length(p$layers)
  expect_setequal(p$layers[[k - 2]]$data$name, c("U1", "U2"))
  expect_setequal(p$layers[[k]]$data$name, c("M", "X", "Y"))
})

test_that("group-level confounding has no adjustment set but Mundlak recovers the effect", {
  mundlak_dag <- "dag { U [latent]; X [exposure]; Y [outcome];
                        U -> X; U -> Y; Z -> Y; X -> Y }"
  s <- status_of(dag_paths_table(mundlak_dag, adjustment_set = "Z"))
  expect_equal(s[["X <- U -> Y"]], "Open")
  expect_warning(dag_paths_table(mundlak_dag, adjusted = TRUE),
                 "No valid adjustment set")

  set.seed(1747)
  n_groups <- 30
  n <- 1500
  G <- sample(seq_len(n_groups), n, replace = TRUE)
  U <- rnorm(n_groups)
  Z <- rnorm(n_groups)
  d <- data.frame(G = G, Z = Z[G])
  d$X <- rnorm(n, U[G])
  d$Y <- rnorm(n, d$X + U[G] + d$Z)
  d$Xbar <- ave(d$X, d$G)

  naive   <- coef(lm(Y ~ X + Z, data = d))[["X"]]
  fixed   <- coef(lm(Y ~ X + factor(G), data = d))[["X"]]
  mundlak <- coef(lm(Y ~ X + Xbar + Z, data = d))[["X"]]
  expect_gt(naive, 1.3)
  expect_equal(mundlak, 1, tolerance = 0.1)
  expect_equal(mundlak, fixed, tolerance = 1e-8)
})
