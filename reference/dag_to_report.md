# Generate an R Markdown Report from a DAG

Writes an R Markdown (`.Rmd`) report that works through a DAG with each
*dagon* function, following the package's vignettes: it draws the DAG
with
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
lists its paths with
[`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
simulates data with
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
(using the path coefficients you supply), works out the true total
effect of the exposure on the outcome from those coefficients, and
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
  n = 2000,
  seed = 1747,
  include_brms = TRUE,
  overwrite = FALSE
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

- n:

  Sample size for the simulated data (default: 2000).

- seed:

  Random seed for the simulated data (default: 1747).

- include_brms:

  Logical. If `TRUE` (the default), the report includes the Bayesian
  (*brms*) section, which runs when the report is rendered if *brms* is
  installed. If `FALSE`, that section is left out.

- overwrite:

  Logical. If `FALSE` (the default), an existing file at
  `report_filename` is not overwritten, and an error is given instead.

## Value

The path of the written report, invisibly.

## Details

The exposure is simulated as binary (so that inverse probability
weighting applies) and all other variables as continuous, so the true
total effect is the sum, over every directed path from the exposure to
the outcome, of the product of the path coefficients along it.

The report is written, not rendered. Render it with
[`rmarkdown::render()`](https://pkgs.rstudio.com/rmarkdown/reference/render.html),
or open it in RStudio and knit it. When it is rendered, the *brms* fits
are saved next to it in a folder named `<report name>_brms-fits` and
reloaded on later renders (see the vignettes).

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
#> Report written to /tmp/RtmpU9cGGB/confounder.Rmd. Render it with rmarkdown::render("/tmp/RtmpU9cGGB/confounder.Rmd").
cat(readLines(path, n = 20), sep = "\n")
#> ---
#> title: "DAG report: effect of X on Y"
#> date: "2026-11-29 21:58"
#> output:
#>   html_document:
#>     toc: true
#> ---
#> 
#> ```{r setup, include = FALSE}
#> knitr::opts_chunk$set(collapse = TRUE, comment = "#>",
#>                       fig.width = 5, fig.height = 3.5, fig.align = "center")
#> # The Bayesian section needs brms (and a working Stan backend); it is
#> # skipped when brms is not installed. cmdstanr is used when CmdStan is
#> # installed, and rstan otherwise.
#> run_brms <- requireNamespace("brms", quietly = TRUE)
#> has_cmdstan <- requireNamespace("cmdstanr", quietly = TRUE) &&
#>   !is.null(cmdstanr::cmdstan_version(error_on_NA = FALSE))
#> options(brms.backend = if (has_cmdstan) "cmdstanr" else "rstan")
#> ```
#> 

if (FALSE) { # \dontrun{
# Default file name, dag_<date>_<time>.Rmd, in the working directory
dag_to_report(dag)

# In a subdirectory of the working directory (created if needed)
dag_to_report(dag, report_filename = "reports/confounder.Rmd")

# Render the report to HTML
rmarkdown::render("reports/confounder.Rmd")
} # }
```
