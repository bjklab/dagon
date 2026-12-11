# Generate an R Markdown Report from a DAG

Writes an R Markdown (`.Rmd`) report that works through a DAG with each
*dagon* function, following the package's vignettes: it draws the DAG
with
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
lists its paths with
[`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
simulates data with
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
(using the path coefficients, binary nodes and outcome type you supply),
works out the true total effect of the exposure on the outcome, and
estimates it by regression, by G-computation with
[`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md),
by inverse probability weighting with
[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md),
and, if *brms* is installed when the report is rendered, by Bayesian
G-computation. A final table compares each estimate with the true
effect.

## Usage

``` r
dag_to_report(
  dag,
  coefficients = NULL,
  report_filename = paste0("dag_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".Rmd"),
  exposure = NULL,
  outcome = NULL,
  binary_nodes = NULL,
  outcome_type = c("continuous", "binary", "poisson"),
  n = 2000,
  seed = 16,
  include_brms = TRUE,
  brms_backend = c("cmdstanr", "stanli", "rstan"),
  overwrite = FALSE,
  poisson_nodes = character(0)
)
```

## Arguments

- dag:

  A `dagitty` object, or a character string specifying a DAG in dagitty
  syntax. Node positions (`pos="x,y"`) in the DAG are used when it is
  drawn.

- coefficients:

  Optional named list (or named numeric vector) of path coefficients,
  passed to
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).
  Each name is either `b_<parent>_<child>` (e.g. `b_X_Y`) or
  `"<parent> -> <child>"` (e.g. `"X -> Y"`). Paths not listed have a
  coefficient of 1. If `NULL` (the default), every path coefficient is
  1.

- report_filename:

  Path of the `.Rmd` file to write. The default,
  `"dag_<date>_<time>.Rmd"` from
  [`Sys.time()`](https://rdrr.io/r/base/Sys.time.html), writes to the
  working directory. A path with a directory part (e.g.
  `"reports/my_dag.Rmd"`) writes to that directory, relative to the
  working directory unless the path is absolute; the directory is
  created if it does not exist.

- exposure:

  Character string naming the exposure. If `NULL`, the variable marked
  `[exposure]` in the DAG is used.

- outcome:

  Character string naming the outcome. If `NULL`, the variable marked
  `[outcome]` in the DAG is used.

- binary_nodes:

  Character vector of the variables to simulate as binary, passed to
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).
  If `NULL` (the default), only the exposure is binary (unless it is in
  `poisson_nodes`). Use `character(0)` for no binary variables. An
  outcome listed here is simulated, and analysed, as binary.

- outcome_type:

  One of `"continuous"` (the default), `"binary"` or `"poisson"` (a
  count): how the outcome is simulated, passed to
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).
  A report analyses one outcome, so `"both"` is not accepted; write one
  report for each outcome type instead.

- n:

  Sample size for the simulated data (default: 2000).

- seed:

  Random seed for the simulated data (default: 16).

- include_brms:

  Logical. If `TRUE` (the default), the report includes the Bayesian
  (*brms*) section, which runs when the report is rendered if *brms* is
  installed. If `FALSE`, that section is left out.

- brms_backend:

  The Stan backend *brms* uses to fit the models in the Bayesian
  section, passed to
  [`brms::brm()`](https://paulbuerkner.com/brms/reference/brm.html) as
  `backend`: `"cmdstanr"` (the default), `"stanli"` (which needs *brms*
  2.24.0 or later) or `"rstan"`. The chosen backend's package must be
  installed when the report is rendered (for `"cmdstanr"`, CmdStan too);
  if it is not, the Bayesian section is skipped with a note. Ignored
  when `include_brms = FALSE`.

- overwrite:

  Logical. If `FALSE` (the default), an existing file at
  `report_filename` is not overwritten, and an error is given instead.

- poisson_nodes:

  Character vector of the variables to simulate as counts, passed to
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).
  An outcome listed here is simulated, and analysed, as a count. None by
  default.

## Value

The path of the written report, invisibly.

## Details

By default the exposure is simulated as binary (so that inverse
probability weighting applies) and all other variables as continuous.
Every effect is the contrast between setting the exposure to 1 and to 0
for everyone: a difference in means for a continuous outcome, a risk
difference for a binary outcome, or a difference in mean counts for a
count (Poisson) outcome. When the outcome and every other variable the
exposure affects are continuous, the true total effect is the sum, over
every directed path from the exposure to the outcome, of the product of
the path coefficients along it. Otherwise (a binary or count outcome, or
a binary or count variable downstream of the exposure), the report works
it out by simulating the DAG twice, with the exposure set to 1 and then
to 0 for a million units.

A binary outcome is analysed with logistic models, G-computation and IPW
estimates on the risk-difference scale, and a Bernoulli *brms* model. A
count outcome is analysed with Poisson models (log link), with every
estimate given as a difference in mean counts. Inverse probability
weighting needs a binary exposure, so with a continuous or count
exposure that section is left out.

Path effects on a count multiply, so the default coefficient of 1 gives
large counts, and an error if they are too large to model; see the
section on count variables in
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).

The report is written, not rendered. Render it with
[`rmarkdown::render()`](https://pkgs.rstudio.com/rmarkdown/reference/render.html),
or open it in RStudio and knit it. When it is rendered, two folders are
made next to it:

- `<report name>_brms-fits`, with the *brms* fits, which are reloaded on
  later renders (see the vignettes).

- `<report name>_plots-tables`, with every plot as png and pdf (named
  after its chunk, e.g. `dag-plot-1.png`, `brms-plot-1.pdf`,
  `summary-dag-true-1.png`) and the *gt* path tables as png and pdf,
  saved with
  [`save_gt_table()`](https://bjklab.github.io/dagon/reference/save_gt_table.md)
  (`paths-table.png`, `paths-adjusted-table.pdf`, ...). Saving the
  tables needs the *webshot2* package and Chrome; without them, the
  tables are shown in the report but not saved, with a note. (rmarkdown
  deletes a folder named `<report name>_files` after rendering, so that
  name is not used.)

## References

Bendixen T, Purzycki BG (2026). *The Data Analyst's Guide to Cause and
Effect*, 1st edition. Sage. Companion website:
<https://theissbendixen.com/dag-book/>

## Examples

``` r
dag <- dagitty::dagitty('dag {
  X [exposure, pos="0,0"]
  Z [pos="1,1"]
  Y [outcome, pos="2,0"]

  Z -> X
  Z -> Y
  X -> Y
}')

# Write a report to a temporary directory, with user-supplied coefficients
path <- dag_to_report(dag,
                      coefficients = list(b_X_Y = 0.5, "Z -> X" = 2),
                      report_filename = file.path(tempdir(), "confounder.Rmd"))
#> Report written to /tmp/RtmpSPy1LG/confounder.Rmd. Render it with rmarkdown::render("/tmp/RtmpSPy1LG/confounder.Rmd").
cat(readLines(path, n = 20), sep = "\n")
#> ---
#> title: "DAG report: effect of X on Y"
#> date: "2026-12-11 05:00"
#> output:
#>   html_document:
#>     toc: true
#>     # The report has no LaTeX math, so MathJax is not needed. Without it,
#>     # pandoc 3.8 or later does not warn that --mathjax is deprecated.
#>     mathjax: null
#> ---
#> 
#> ```{r setup, include = FALSE}
#> knitr::opts_chunk$set(collapse = TRUE, comment = "#>",
#>                       fig.width = 5, fig.height = 3.5, fig.align = "center")
#> 
#> # Every plot is saved in this folder as png and pdf, named after its chunk
#> # (the png is the one shown in the report), and so is every gt table.
#> # (The folder cannot be <report name>_files: rmarkdown deletes that folder.)
#> outputs_dir <- "confounder_plots-tables"
#> dir.create(outputs_dir, showWarnings = FALSE)

# A binary outcome, and a binary confounder as well as a binary exposure
path2 <- dag_to_report(dag, binary_nodes = c("X", "Z"),
                       outcome_type = "binary",
                       report_filename = file.path(tempdir(), "binary.Rmd"))
#> Report written to /tmp/RtmpSPy1LG/binary.Rmd. Render it with rmarkdown::render("/tmp/RtmpSPy1LG/binary.Rmd").

# A count outcome, with smaller coefficients to keep the counts realistic
path3 <- dag_to_report(dag, outcome_type = "poisson",
                       coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.3),
                       report_filename = file.path(tempdir(), "count.Rmd"))
#> Report written to /tmp/RtmpSPy1LG/count.Rmd. Render it with rmarkdown::render("/tmp/RtmpSPy1LG/count.Rmd").

if (FALSE) { # \dontrun{
# Default file name, dag_<date>_<time>.Rmd, in the working directory
dag_to_report(dag)

# In a subdirectory of the working directory (created if needed)
dag_to_report(dag, report_filename = "reports/confounder.Rmd")

# Render the report to HTML
rmarkdown::render("reports/confounder.Rmd")
} # }
```
