effect_dag <- dagitty::dagitty("dag {
  X [exposure]
  Y [outcome]
  X -> M -> Y
  X -> Y
  Z -> X
  Z -> Y
}")

test_that("plot_dag_custom colours and sizes edges given in edge_values", {
  p <- plot_dag_custom(effect_dag,
                       edge_values = c("X -> Y" = 2, b_Z_Y = -1))
  expect_no_error(ggplot2::ggplot_build(p))

  e <- p$layers[[1]]$data
  e <- e[!is.na(e$to), ]
  key <- paste(e$name, e$to)
  expect_equal(e$edge_colour[key == "X Y"], "#2166AC")
  expect_equal(e$edge_colour[key == "Z Y"], "#B2182B")
  expect_equal(e$edge_colour[key == "X M"], "grey70")
  # Width grows with the size of the value; the largest gets the widest
  expect_gt(e$edge_width[key == "X Y"], e$edge_width[key == "Z Y"])
  expect_equal(e$edge_width[key == "X Y"], 3.5)
  expect_equal(e$edge_width[key == "X M"], 0.4)
})

test_that("edge_max sets a common width scale", {
  p <- plot_dag_custom(effect_dag, edge_values = c("X -> Y" = 1), edge_max = 2)
  e <- p$layers[[1]]$data
  expect_equal(e$edge_width[which(e$name == "X" & e$to == "Y")], 0.6 + 2.9 / 2)
})

test_that("plot_dag_custom edges are unchanged without edge_values", {
  p <- plot_dag_custom(effect_dag)
  expect_false("edge_colour" %in% names(p$layers[[1]]$data))
})

test_that("edge_values must name directed edges in the DAG", {
  expect_error(plot_dag_custom(effect_dag, edge_values = c("Y -> X" = 1)),
               "not matching")
  expect_error(plot_dag_custom(effect_dag, edge_values = c(1)), "named")
  expect_error(plot_dag_custom(effect_dag, edge_values = c("X -> Y" = 1, b_X_Y = 2)),
               "more than one")
  expect_error(plot_dag_custom(effect_dag, edge_values = c("X -> Y" = NA)),
               "finite")
  expect_error(plot_dag_custom(effect_dag, edge_values = c("X -> Y" = 1),
                               edge_max = -1), "edge_max")
})

test_that("plot_dag_effect draws the effect on every causal path edge", {
  p <- plot_dag_effect(effect_dag, effect = -0.5)
  expect_s3_class(p, "ggplot")
  e <- p$layers[[1]]$data
  e <- e[!is.na(e$to), ]
  key <- paste(e$name, "->", e$to)
  causal <- c("X -> M", "M -> Y", "X -> Y")
  expect_true(all(e$edge_colour[key %in% causal] == "#B2182B"))
  expect_true(all(e$edge_colour[!key %in% causal] == "grey70"))
  expect_no_error(ggplot2::ggplot_build(p))

  pos <- plot_dag_effect(effect_dag, effect = 1, edge_max = 2)
  e <- pos$layers[[1]]$data
  expect_true(all(e$edge_colour[!is.na(e$to) & e$name == "X"] == "#2166AC"))
})

test_that("plot_dag_effect finds the exposure and outcome, or takes them", {
  expect_setequal(causal_path_edges(dagitty::dagitty("dag { A -> B -> C; A -> C }"), "A", "C"),
                  c("A -> B", "B -> C", "A -> C"))
  p <- plot_dag_effect("dag { A -> B -> C; Z -> C }", 1, exposure = "A", outcome = "C")
  e <- p$layers[[1]]$data
  expect_equal(sort(paste(e$name, e$to)[e$edge_colour == "#2166AC"]), c("A B", "B C"))
  expect_error(plot_dag_effect("dag { A -> B }", 1), "exposure")
  expect_error(plot_dag_effect(effect_dag, 1, exposure = "Q"), "not a variable")
  expect_error(plot_dag_effect(effect_dag, c(1, 2)), "single")
})

test_that("plot_dag_effect with no causal path draws all edges grey", {
  p <- plot_dag_effect("dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y }", 1)
  e <- p$layers[[1]]$data
  expect_true(all(e$edge_colour[!is.na(e$to)] == "grey70"))
})
