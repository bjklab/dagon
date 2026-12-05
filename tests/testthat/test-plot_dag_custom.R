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
    c("X", "\"M1\"", "X[t]", "M[p*\",\"*t]", "M[p*\",\"*t+\"1\"]", "Y[t-\"1\"]",
      "Y[p*\",\"*t+\"12\"]", "mu[p*\",\"*t]", "Mu[p*\",\"*t]", "Sigma",
      "X[alpha]")
  )
  # Subscripts are joined by a bare comma, not list(), which adds a space;
  # an offset in the middle still parses
  expect_equal(format_node_label("A_i_tm1_k"), "A[i*\",\"*t-\"1\"*\",\"*k]")
  expect_length(parse(text = format_node_label("A_i_tm1_k")), 1)
  # p1 / m1 need a character before them to count as an offset
  expect_equal(format_node_label(c("X_p1", "X_m2")), c("X[\"p1\"]", "X[\"m2\"]"))
  # Digits are strings, so bold() draws them bold; Greek variants stay symbols
  expect_equal(format_node_label(c("X_1", "theta1_t")), c("X[\"1\"]", "theta1[t]"))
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
               "Y[t] %~% X[t] + M[p * \",\" * t - \"1\"]")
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
  expect_equal(obs$label[obs$name == "M_p_tp1"], "bold(M[p*\",\"*t+\"1\"])")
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

test_that("latent circles grow to fit wide labels, and text shrinks past a limit", {
  fit <- fit_latent_circles(
    paste0("bold(", format_node_label(c("U", "U_p_tp1", "Ulongname_p_tp1")), ")"),
    node_size = 9, text_size = 4.5)
  # A single letter keeps the default circle and text
  expect_equal(fit$circle_size[1], 9)
  expect_equal(fit$text_size[1], 4.5)
  # Two subscripts: a larger circle, same text
  expect_gt(fit$circle_size[2], 9)
  expect_lte(fit$circle_size[2], 18)
  expect_equal(fit$text_size[2], 4.5)
  # Too wide for twice the circle: the largest circle, smaller text
  expect_equal(fit$circle_size[3], 18)
  expect_lt(fit$text_size[3], 4.5)

  expect_equal(fit_latent_circles(character(0), 9, 4.5),
               list(circle_size = numeric(0), text_size = numeric(0)))
})

test_that("plot_dag_custom sizes each latent circle and leaves no stray device", {
  devices <- grDevices::dev.list()
  p <- plot_dag_custom("dag { U [latent]; mu_p_tp1 [latent]; U -> X; mu_p_tp1 -> X }")
  expect_equal(grDevices::dev.list(), devices)
  k <- length(p$layers)
  circles <- p$layers[[k - 2]]$data
  expect_gt(circles$circle_size[circles$name == "mu_p_tp1"],
            circles$circle_size[circles$name == "U"])
  expect_no_error(ggplot2::ggplot_build(p))
})

test_that("plot_dag_custom expands the plot and does not clip labels", {
  p <- plot_dag_custom("dag { X -> Y }")
  expect_equal(p$scales$get_scales("x")$expand, ggplot2::expansion(mult = 0.1))
  expect_equal(p$scales$get_scales("y")$expand, ggplot2::expansion(mult = 0.1))
  expect_equal(p$coordinates$clip, "off")

  p2 <- plot_dag_custom("dag { X -> Y }", expand = c(0.2, 0.3))
  expect_equal(p2$scales$get_scales("x")$expand, ggplot2::expansion(mult = 0.2))
  expect_equal(p2$scales$get_scales("y")$expand, ggplot2::expansion(mult = 0.3))

  expect_error(plot_dag_custom("dag { X -> Y }", expand = -1), "expand")
  expect_error(plot_dag_custom("dag { X -> Y }", expand = c(1, 2, 3)), "expand")
})
