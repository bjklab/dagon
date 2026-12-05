#' Save a gt table as png and pdf
#'
#' Saves a *gt* table, such as one from [dag_paths_table()], as image files
#' named `<name>.png` and `<name>.pdf` in `dir`. The png is made with
#' [gt::gtsave()]. The pdf is printed by Chrome on a page the size of the
#' table, so it holds just the table, as vector text and lines.
#' ([gt::gtsave()] would print it at the top of a full letter page.)
#' [dag_to_report()] reports use it to save their path tables.
#'
#' Both formats need Chrome (or Chromium) and the *webshot2* package, which
#' installs *chromote*.
#'
#' @param table A `gt_tbl` object.
#' @param name File name without an extension, e.g. `"paths-table"`.
#' @param dir Directory to save the files in, created if needed. Defaults to
#'   the working directory.
#' @param formats Which files to write: `"png"`, `"pdf"` or both (the
#'   default).
#' @param expand Space around the table, in pixels.
#'
#' @return The paths of the saved files, invisibly.
#'
#' @examples
#' \dontrun{
#' # Needs Chrome and the webshot2 package
#' tab <- dag_paths_table("dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }")
#' save_gt_table(tab, "paths-table", dir = tempdir())
#' }
#'
#' @seealso [dag_paths_table()], [gt::gtsave()]
#' @export
save_gt_table <- function(table, name, dir = ".", formats = c("png", "pdf"),
                          expand = 5) {
  if (!inherits(table, "gt_tbl")) {
    stop("`table` must be a gt table (a `gt_tbl` object).", call. = FALSE)
  }
  if (!is.character(name) || length(name) != 1 || is.na(name) || !nzchar(name)) {
    stop("`name` must be a single file name, without an extension.", call. = FALSE)
  }
  formats <- unique(match.arg(formats, c("png", "pdf"), several.ok = TRUE))
  if (!requireNamespace("webshot2", quietly = TRUE)) {
    stop("Saving gt tables as png or pdf needs the webshot2 package: ",
         "install.packages(\"webshot2\").", call. = FALSE)
  }
  if (!dir.exists(dir)) dir.create(dir, recursive = TRUE)

  files <- file.path(dir, paste0(name, ".", formats))
  names(files) <- formats
  if ("png" %in% formats) {
    gt::gtsave(table, files[["png"]], expand = expand)
  }
  if ("pdf" %in% formats) {
    save_gt_pdf(table, files[["pdf"]], expand = expand)
  }
  invisible(unname(files))
}

# Print a gt table to pdf with Chrome, on a page cropped to the table.
save_gt_pdf <- function(table, file, expand = 5) {
  html <- tempfile(fileext = ".html")
  on.exit(unlink(html), add = TRUE)
  gt::gtsave(table, html)

  session <- chromote::ChromoteSession$new()
  on.exit(session$close(), add = TRUE)
  loaded <- session$Page$loadEventFired(wait_ = FALSE)
  session$Page$navigate(paste0("file://", normalizePath(html, "/")), wait_ = FALSE)
  session$wait_for(loaded)

  # Move the table to the top-left corner, with `expand` px of padding, and
  # measure where it ends (in CSS px; Chrome prints 96 px to the inch)
  js <- sprintf(paste(
    "(() => {",
    "  document.body.style.margin = '0';",
    "  document.body.style.padding = '%spx';",
    "  const table = document.querySelector('table');",
    "  for (let el = table.parentElement; el && el !== document.body; el = el.parentElement) {",
    "    el.style.margin = '0'; el.style.padding = '0';",
    "  }",
    "  table.style.margin = '0';",
    "  const box = table.getBoundingClientRect();",
    "  return [box.right, box.bottom];",
    "})()"), expand)
  size <- session$Runtime$evaluate(js, returnByValue = TRUE)$result$value
  size <- (unlist(size) + expand + 1) / 96

  session$screenshot_pdf(filename = file, pagesize = size, margins = 0,
                         units = "in", print_background = TRUE)
  invisible(file)
}
