skip_if_no_chrome <- function() {
  skip_if_not_installed("webshot2")
  skip_if_not_installed("chromote")
  skip_on_cran()
  chrome <- tryCatch(chromote::find_chrome(), error = function(e) NULL)
  skip_if(is.null(chrome) || !nzchar(chrome), "Chrome is not available")
}

table_dag <- "dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }"

test_that("save_gt_table writes png and a cropped one-page pdf", {
  skip_if_no_chrome()
  dir <- file.path(withr::local_tempdir(), "tables")
  files <- suppressMessages(
    save_gt_table(dag_paths_table(table_dag), "paths-table", dir = dir))
  expect_equal(basename(files), c("paths-table.png", "paths-table.pdf"))
  expect_true(all(file.exists(files)))

  # The pdf page is the size of the table, far smaller than a letter page
  # (612 x 792 pt)
  pdf <- readBin(files[2], "raw", file.size(files[2]))
  pdf <- rawToChar(pdf[pdf != as.raw(0)])
  Encoding(pdf) <- "bytes"
  boxes <- regmatches(pdf, gregexpr("/MediaBox *\\[[^]]*\\]", pdf, useBytes = TRUE))[[1]]
  expect_length(boxes, 1)  # one page
  size <- as.numeric(strsplit(trimws(sub(".*\\[(.*)\\]", "\\1", boxes[1], useBytes = TRUE)),
                              " +")[[1]])[3:4]
  expect_lt(size[1], 400)
  expect_lt(size[2], 300)
})

test_that("save_gt_table can write one format", {
  skip_if_no_chrome()
  dir <- withr::local_tempdir()
  files <- suppressMessages(
    save_gt_table(dag_paths_table(table_dag), "t", dir = dir, formats = "pdf"))
  expect_equal(basename(files), "t.pdf")
  expect_false(file.exists(file.path(dir, "t.png")))
})

test_that("save_gt_table checks its inputs", {
  expect_error(save_gt_table(data.frame(a = 1), "t"), "gt table")
  tab <- dag_paths_table(table_dag)
  expect_error(save_gt_table(tab, c("a", "b")), "single file name")
  expect_error(save_gt_table(tab, "t", formats = "svg"), "should be one of")
})
