test_that("plot_dag_custom returns a ggplot for dagitty objects and strings", {
  dag <- dagitty::dagitty("dag { U [latent]; U -> X; U -> Y; X -> Y }")
  p <- plot_dag_custom(dag)
  expect_s3_class(p, "ggplot")

  p2 <- plot_dag_custom("dag { A -> B -> C }")
  expect_s3_class(p2, "ggplot")
})

test_that("plot_dag_custom separates latent and observed nodes", {
  dag <- dagitty::dagitty("dag { U [latent]; U -> X; U -> Y; X -> Y }")
  p <- plot_dag_custom(dag)

  # final layers: latent circles, latent text, observed labels
  k <- length(p$layers)
  expect_setequal(p$layers[[k - 2]]$data$name, "U")
  expect_setequal(p$layers[[k - 1]]$data$name, "U")
  expect_setequal(p$layers[[k]]$data$name, c("X", "Y"))
})

test_that("plot_dag_custom handles DAGs without latent nodes", {
  p <- plot_dag_custom("dag { A -> B }")
  k <- length(p$layers)
  expect_equal(nrow(p$layers[[k - 2]]$data), 0)
  expect_setequal(p$layers[[k]]$data$name, c("A", "B"))
})

test_that("plot_dag_custom renders without error", {
  p <- plot_dag_custom("dag { U [latent]; U -> X -> Y }")
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("plot_dag_custom rejects invalid input", {
  expect_error(plot_dag_custom(42), "dagitty")
})

test_that("format_node_label handles subscripts, offsets and Greek letters", {
  expect_equal(
    format_node_label(c("X", "M1", "X_t", "M_p_t", "M_p_tp1", "Y_tm1",
                        "Y_p_tp12", "mu_p_t", "Mu_p_t", "Sigma", "X_alpha")),
    c("X", "M1", "X[t]", "M[list(p, t)]", "M[list(p, t+1)]", "Y[t-1]",
      "Y[list(p, t+12)]", "mu[list(p, t)]", "Mu[list(p, t)]", "Sigma",
      "X[alpha]")
  )
  # p1 / m1 need a character before them to count as an offset
  expect_equal(format_node_label(c("X_p1", "X_m2")), c("X[p1]", "X[m2]"))
  expect_equal(format_node_label(character(0)), character(0))
  expect_true(is.na(format_node_label(NA_character_)))
  expect_error(format_node_label(1), "character")
})

test_that("format_node_label falls back to plain text for unusable names", {
  labels <- format_node_label(c("X__t", "X_", "_X", "2X", "X Y"))
  expect_equal(labels, c("\"X__t\"", "\"X_\"", "\"_X\"", "\"2X\"", "\"X Y\""))
  for (l in labels) expect_length(parse(text = l), 1)
})

test_that("format_node_label output is valid plotmath", {
  labels <- format_node_label(c("M_p_tp1", "mu_p_t", "Y_tm1", "X__t"))
  expect_no_error(lapply(labels, function(l) parse(text = l)))
})

test_that("format_formula_label formats each variable and draws ~", {
  expect_equal(format_formula_label("Y_t ~ X_t + M_p_tm1"),
               "Y[t] %~% X[t] + M[list(p, t - 1)]")
  expect_equal(format_formula_label(Y ~ X + mu_p), "Y %~% X + mu[p]")
  expect_equal(format_formula_label(c("Y ~ X", "Y ~ X + Z")),
               c("Y %~% X", "Y %~% X + Z"))
  expect_equal(format_formula_label("~ X_t"), "\"\" %~% X[t]")
  expect_error(format_formula_label(1), "formula")
})

test_that("plot_dag_custom formats node labels as bold plotmath", {
  dag <- dagitty::dagitty("dag { mu_p [latent]; mu_p -> X_p_t; X_p_t -> M_p_tp1 }")
  p <- plot_dag_custom(dag)
  k <- length(p$layers)
  obs <- p$layers[[k]]$data
  expect_equal(obs$label[obs$name == "M_p_tp1"], "bold(M[list(p, t+1)])")
  expect_equal(p$layers[[k - 1]]$data$label, "bold(mu[p])")
  expect_true(p$layers[[k]]$geom_params$parse)
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("plot_dag_custom node_labels can be FALSE or a named vector", {
  dag <- dagitty::dagitty("dag { X_t -> Y_t }")
  raw <- plot_dag_custom(dag, node_labels = FALSE)
  d <- raw$layers[[length(raw$layers)]]$data
  expect_setequal(d$label, c("bold(\"X_t\")", "bold(\"Y_t\")"))

  custom <- plot_dag_custom(dag, node_labels = c(Y_t = "bar(Y)[t]"))
  d <- custom$layers[[length(custom$layers)]]$data
  expect_equal(d$label[d$name == "Y_t"], "bold(bar(Y)[t])")
  expect_equal(d$label[d$name == "X_t"], "bold(X[t])")

  # Labels that are not plotmath are drawn as text
  text <- plot_dag_custom(dag, node_labels = c(Y_t = "Health outcome"))
  d <- text$layers[[length(text$layers)]]$data
  expect_equal(d$label[d$name == "Y_t"], "bold(\"Health outcome\")")

  expect_error(plot_dag_custom(dag, node_labels = c(Z = "Z")), "not in the DAG")
  expect_error(plot_dag_custom(dag, node_labels = "Y"), "named character")
  expect_error(plot_dag_custom(dag, node_labels = 1), "named character")
})

test_that("plot_dag_custom uses labels from ggdag::dagify()", {
  dag <- ggdag::dagify(Y ~ X, labels = c(X = "alpha[t]"))
  p <- plot_dag_custom(dag)
  d <- p$layers[[length(p$layers)]]$data
  expect_equal(d$label[d$name == "X"], "bold(alpha[t])")
  expect_equal(d$label[d$name == "Y"], "bold(Y)")
})
