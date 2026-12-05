# Save a gt table as png and pdf

Saves a *gt* table, such as one from
[`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
as image files named `<name>.png` and `<name>.pdf` in `dir`. The png is
made with
[`gt::gtsave()`](https://gt.rstudio.com/reference/gtsave.html). The pdf
is printed by Chrome on a page the size of the table, so it holds just
the table, as vector text and lines.
([`gt::gtsave()`](https://gt.rstudio.com/reference/gtsave.html) would
print it at the top of a full letter page.)
[`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
reports use it to save their path tables.

## Usage

``` r
save_gt_table(table, name, dir = ".", formats = c("png", "pdf"), expand = 5)
```

## Arguments

- table:

  A `gt_tbl` object.

- name:

  File name without an extension, e.g. `"paths-table"`.

- dir:

  Directory to save the files in, created if needed. Defaults to the
  working directory.

- formats:

  Which files to write: `"png"`, `"pdf"` or both (the default).

- expand:

  Space around the table, in pixels.

## Value

The paths of the saved files, invisibly.

## Details

Both formats need Chrome (or Chromium) and the *webshot2* package, which
installs *chromote*.

## See also

[`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
[`gt::gtsave()`](https://gt.rstudio.com/reference/gtsave.html)

## Examples

``` r
if (FALSE) { # \dontrun{
# Needs Chrome and the webshot2 package
tab <- dag_paths_table("dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }")
save_gt_table(tab, "paths-table", dir = tempdir())
} # }
```
