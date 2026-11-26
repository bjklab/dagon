paths_dag <- "dag {
  X [exposure]
  Y [outcome]
  Z -> X
  Z -> Y
  X -> M -> Y
  X -> C <- Y
}"

status_of <- function(tbl) {
  d <- as.data.frame(tbl[["_data"]])
  stats::setNames(d$open, d$paths)
}

test_that("dag_paths_table returns a gt table of paths and statuses", {
  tbl <- dag_paths_table(paths_dag)
  expect_s3_class(tbl, "gt_tbl")
  expect_named(tbl[["_data"]], c("paths", "open"))
  expect_setequal(tbl[["_data"]]$paths,
                  c("X -> C <- Y", "X -> M -> Y", "X <- Z -> Y"))
  expect_true(all(tbl[["_data"]]$open %in% c("Open", "Closed")))
})

test_that("unadjusted paths are open unless they pass through a collider", {
  s <- status_of(dag_paths_table(paths_dag))
  expect_equal(s[["X -> M -> Y"]], "Open")
  expect_equal(s[["X <- Z -> Y"]], "Open")
  expect_equal(s[["X -> C <- Y"]], "Closed")
})

test_that("adjusted = TRUE uses the minimal adjustment set", {
  tbl <- dag_paths_table(paths_dag, adjusted = TRUE)
  s <- status_of(tbl)
  expect_equal(s[["X <- Z -> Y"]], "Closed")
  expect_equal(s[["X -> M -> Y"]], "Open")
  expect_equal(s[["X -> C <- Y"]], "Closed")
  expect_match(tbl[["_source_notes"]][[1]], "minimal adjustment set: Z",
               fixed = TRUE)
})

test_that("a supplied adjustment_set is used and implies adjustment", {
  tbl <- dag_paths_table(paths_dag, adjustment_set = c("Z", "M", "C"))
  s <- status_of(tbl)
  expect_equal(s[["X -> C <- Y"]], "Open")    # conditioning on a collider
  expect_equal(s[["X -> M -> Y"]], "Closed")  # conditioning on a mediator
  expect_equal(s[["X <- Z -> Y"]], "Closed")
  expect_match(tbl[["_source_notes"]][[1]], "Adjusted for: Z, M, C",
               fixed = TRUE)
})

test_that("the source note states when no adjustment is made", {
  tbl <- dag_paths_table(paths_dag)
  expect_match(tbl[["_source_notes"]][[1]], "Unadjusted", fixed = TRUE)

  tbl2 <- dag_paths_table("dag { X [exposure]; Y [outcome]; X -> Y }",
                          adjusted = TRUE)
  expect_match(tbl2[["_source_notes"]][[1]], "(none needed)", fixed = TRUE)
})

test_that("a latent confounder triggers a warning when adjusting", {
  dag <- "dag { U [latent]; X [exposure]; Y [outcome]; U -> X; U -> Y; X -> Y }"
  expect_warning(tbl <- dag_paths_table(dag, adjusted = TRUE),
                 "No valid adjustment set")
  expect_equal(status_of(tbl)[["X <- U -> Y"]], "Open")
})

test_that("from and to can be given explicitly", {
  tbl <- dag_paths_table("dag { A -> B -> C }", from = "A", to = "C")
  expect_equal(tbl[["_data"]]$paths, "A -> B -> C")

  expect_error(dag_paths_table("dag { A -> B }"), "`from`")
  expect_error(dag_paths_table("dag { A -> B }", from = "A"), "`to`")
  expect_error(dag_paths_table("dag { A -> B }", from = "A", to = "A"),
               "different")
  expect_error(dag_paths_table("dag { A -> B }", from = "A", to = "Q"), "Q")
})

test_that("DAGs with no paths between the variables give an empty table", {
  tbl <- dag_paths_table("dag { A; B }", from = "A", to = "B")
  expect_equal(nrow(tbl[["_data"]]), 0)
  expect_no_error(gt::as_raw_html(tbl))
})

test_that("open paths are styled in red italics and the table renders", {
  tbl <- dag_paths_table(paths_dag)
  styles <- tbl[["_styles"]]
  expect_equal(nrow(styles), 2)  # two open paths
  html <- gt::as_raw_html(tbl)
  expect_match(html, "italic", fixed = TRUE)
  expect_match(html, "Paths X -&gt; Y", fixed = TRUE)
})

test_that("invalid arguments are rejected", {
  expect_error(dag_paths_table(paths_dag, adjusted = "yes"), "adjusted")
  expect_error(dag_paths_table(paths_dag, adjustment_set = 1), "adjustment_set")
  expect_error(dag_paths_table(paths_dag, adjustment_set = "Q"), "Q")
})
