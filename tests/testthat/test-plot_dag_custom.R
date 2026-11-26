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
