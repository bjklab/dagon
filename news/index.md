# Changelog

## dagon 0.2.4

### New features

- Count (Poisson) variables can be simulated and analysed:

  - [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
    has a new `poisson_nodes` argument, and `outcome_type = "poisson"`
    for a count outcome. Counts are drawn with
    [`rpois()`](https://rdrr.io/r/stats/Poisson.html) and a log link. It
    warns when one count affects another by more than 0.25 on the log
    scale, which can make it extremely large.
  - [`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md)
    and
    [`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
    have a new `outcome_type` argument: `"continuous"`, `"binary"` or
    `"poisson"`. For a count outcome, G-computation gives a difference
    in mean counts, and IPW gives a marginal log rate ratio
    (`ipw_estimate`) and a difference in mean counts (`ipw_difference`).
    `is_binary_outcome` still works.
  - [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
    has the same `poisson_nodes` and `outcome_type = "poisson"`, with
    Poisson regression and *brms* models, and every estimate given as a
    difference in mean counts. Inverse probability weighting still needs
    a binary exposure, so it is left out for a count exposure. Counts
    too large to model give an error before the report is written.

- A new vignette,
  [`vignette("data-types")`](https://bjklab.github.io/dagon/articles/data-types.md),
  simulates one DAG with a continuous, a binary and a count outcome,
  using the same path coefficients, and explains how the data type
  changes the effect’s size and scale, the choice of model, odds ratios,
  coefficient sizes for counts, and the intervals from Poisson models.

## dagon 0.2.3

### New features

- [`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md)
  has a new `node_labels` argument, `TRUE` by default, which formats
  node names in the paths, the default column label and the source note
  as
  [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  does: underscores become subscripts (`M_p_tp1` is shown as M with the
  subscript p,t+1) and Greek letter names become Greek letters. The
  edges in paths are drawn as arrows. The table’s data keep the paths as
  dagitty writes them. Use `node_labels = FALSE` for the plain names.
  The formatting is HTML, so it shows in the RStudio viewer, R Markdown
  reports and
  [`save_gt_table()`](https://bjklab.github.io/dagon/reference/save_gt_table.md)
  files.

- [`format_node_html()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  makes the labels of
  [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  as HTML rather than plotmath, for tables.

## dagon 0.2.2

### Minor improvements

- [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  now joins several subscripts with a bare comma, so `M_p_t` is drawn as
  M with subscript p,t and no space after the comma (`M[p*","*t]`, was
  `M[list(p, t)]`). This changes node labels in
  [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  and
  [`plot_dag_effect()`](https://bjklab.github.io/dagon/reference/plot_dag_effect.md)
  and the formula labels from
  [`format_formula_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md).

## dagon 0.2.1

### Minor improvements

- The three DAGs at the end of the Summary of
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  reports are now separate figures, one after the other, each in its own
  chunk (`summary-dag-true`, `summary-dag-unadjusted` and
  `summary-dag-adjusted`), so each is saved as its own png and pdf. They
  are no longer joined with *patchwork*, which reports no longer need.

## dagon 0.2.0

### New features

- Rendering a
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  report now also makes a folder named `<report name>_plots-tables` next
  to it, beside the `<report name>_brms-fits` folder. It holds every
  plot as png and pdf, named after its chunk (e.g. `dag-plot-1.png`,
  `brms-plot-1.pdf`, `summary-dags-1.png`), and the *gt* path tables as
  png and pdf (`paths-table.png`, `paths-adjusted-table.pdf`). Saving
  the tables needs the *webshot2* package and Chrome; without *webshot2*
  the tables are shown but not saved, with a note in the report. The
  folder is not named `<report name>_files`, because rmarkdown deletes
  that folder after rendering. The chunk that draws the DAG is now
  labelled `dag-plot` (it was `plot`).

- [`save_gt_table()`](https://bjklab.github.io/dagon/reference/save_gt_table.md)
  saves a *gt* table, such as one from
  [`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
  as png and pdf. The pdf is printed by Chrome on a page cropped to the
  table ([`gt::gtsave()`](https://gt.rstudio.com/reference/gtsave.html)
  prints it at the top of a full letter page). It needs *webshot2* and
  Chrome; *webshot2* and *chromote* are new suggested packages.

## dagon 0.1.9

### Minor improvements

- The subtitles of the Bayesian panels in the Summary DAG figure of
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  reports draw each model’s formula with
  [`format_formula_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md),
  so its variables have subscripts and Greek letters like the DAGs and
  the posterior plot. As plotmath has no line breaks, the subtitle is
  one line: “Bayesian G-computation: ; posterior median: ”.

## dagon 0.1.8

### Minor improvements

- [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  leaves room around the nodes with
  [`ggdag::expand_plot()`](https://r-causal.github.io/ggdag/reference/expand_plot.html)
  (10% on each side by default, set with the new `expand` argument) and
  draws labels in full even where they reach past the panel, so node
  labels at the edges are no longer cut off. This also applies to
  [`plot_dag_effect()`](https://bjklab.github.io/dagon/reference/plot_dag_effect.md)
  and the DAG figures in
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  reports.

- Latent (circled) nodes in
  [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  get a circle large enough to hold their label, such as one with
  several subscripts, up to twice `node_size`. A label too wide even for
  that is drawn smaller to fit.

### Bug fixes

- Node labels with digits, such as `U1`, `M1` or the `1` in `M_p_tp1`,
  are drawn fully in bold. Plotmath draws the digits of symbols and
  numbers in plain type even inside `bold()`, so
  [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  now writes the parts of a name that contain digits as plotmath strings
  (`"M1"`, `M[list(p, t+"1")]`), which are drawn bold.

- Reports written by
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  turn MathJax off (`mathjax: null`), since they contain no LaTeX math.
  Rendering them with pandoc 3.8 or later no longer prints the warning
  “Deprecated: –mathjax”, which rmarkdown’s default MathJax option
  causes. The reports also no longer load MathJax.

## dagon 0.1.7

### New features

- [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  turns node names into plotmath labels. Each underscore starts a
  subscript, so `M_p_t` is drawn as M with subscripts p and t
  (`M[list(p, t)]`). A subscript ending in `p` or `m` and a number,
  after another character, adds or subtracts that number, so `M_p_tp1`
  is drawn as `M[list(p, t+1)]` and `Y_tm1` as `Y[t-1]`. Greek letter
  names are drawn as Greek letters, so `mu_p_t` is drawn as
  `mu[list(p, t)]`.
  [`format_formula_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  does the same for the variables in a model formula, for plot legends.

- [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  has a new `node_labels` argument. By default (`TRUE`) node names are
  formatted with
  [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md),
  and labels set with the `labels` argument of
  [`ggdag::dagify()`](https://r-causal.github.io/ggdag/reference/dagify.html)
  are used for the nodes they name. `FALSE` draws names as written, and
  a named character vector gives plotmath labels for chosen nodes. Names
  without underscores or Greek letters, such as `X` or `M1`, are drawn
  as before.

- [`plot_dag_effect()`](https://bjklab.github.io/dagon/reference/plot_dag_effect.md)
  draws a DAG with an effect of the exposure on the outcome, such as a
  true effect or an estimate, on the edges of every causal path between
  them: blue for a positive effect, red for a negative one, and wider
  for a larger one. Its `edge_max` argument puts several plots on the
  same scale. Other edges are drawn thin and grey.

- [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  has new `edge_values` and `edge_max` arguments to colour and size
  chosen edges by a value, such as a path coefficient. Edges are named
  as in the `coefficients` argument of
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).

- The Summary of
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  reports ends with a figure of three DAGs, one above the other, drawn
  with
  [`plot_dag_effect()`](https://bjklab.github.io/dagon/reference/plot_dag_effect.md)
  on a common scale: the simulated true effect, and the unadjusted and
  adjusted Bayesian G-computation estimates (posterior medians), with
  each model’s formula in its subtitle. It needs *brms* and *patchwork*,
  and is skipped with a note if *patchwork* is not installed.
  *patchwork* is a new suggested package, and *ggraph* (already used by
  *ggdag*) is a new import.

- The posterior plot in
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  reports draws each model’s formula in its legend with
  [`format_formula_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md),
  and the exposure and outcome in its x-axis title with
  [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md).

### Minor improvements

- The posterior density curves in the vignettes and in
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  reports are drawn only over each model’s own posterior draws
  (`trim = TRUE`), so they no longer run along the x-axis under the
  other models’ curves.

## dagon 0.1.6

### New features

- [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  has a new `brms_backend` argument for the Stan backend *brms* uses in
  the report’s Bayesian section: `"cmdstanr"` (the default), `"stanli"`
  (which needs *brms* 2.24.0 or later) or `"rstan"`. It is written at
  the top of the report and passed to
  [`brms::brm()`](https://paulbuerkner.com/brms/reference/brm.html),
  replacing the report’s automatic choice between cmdstanr and rstan. If
  *brms* or the backend is not installed when the report is rendered,
  the Bayesian section is skipped with a note saying why.

## dagon 0.1.5

### New features

- [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  has new `binary_nodes` and `outcome_type` arguments, passed to
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).
  By default only the exposure is binary and the outcome is continuous,
  as before. A binary outcome is analysed with logistic regression,
  G-computation and IPW on the risk-difference scale, and a Bernoulli
  *brms* model. When the outcome, or a variable downstream of the
  exposure, is binary, the true effect is found by simulating the DAG
  with the exposure set to 1 and then to 0. With a continuous exposure,
  the IPW section is left out. `outcome_type = "both"` is not accepted,
  because a report analyses one outcome.

### Bug fixes

- The posterior plots in
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  reports and in the vignettes draw unfilled density curves instead of
  semi-transparent filled densities, so they render on graphics devices
  without transparency support, such as on some Linux systems, where the
  filled densities failed with a transparency error.

## dagon 0.1.4

### Breaking changes

- The default `seed` of
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
  and
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  is now 16 (it was 1747), so code that relies on the default simulates
  different data. Pass `seed = 1747` to reproduce earlier results. The
  seed in reports written by
  [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  for the *brms* fits is also 16.

### Documentation

- The vignettes use seed 16 for their simulations and *brms* fits, and
  their saved *brms* fits have been refitted. The README examples also
  use seed 16.

## dagon 0.1.3

### New features

- [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  writes an R Markdown report for a DAG that follows the vignettes’
  workflow with every *dagon* function: it draws the DAG, lists its
  paths and adjustment set, simulates data with user-supplied path
  coefficients, works out the true total effect from them, and compares
  it with regression, G-computation, inverse probability weighting and
  Bayesian (*brms*) G-computation estimates. The report is saved to the
  working directory as `dag_<date>_<time>.Rmd` by default, or to a
  subdirectory given in `report_filename` (created if needed). Its
  *brms* fits are saved next to it and reloaded on later renders;
  `include_brms = FALSE` leaves the Bayesian section out.

## dagon 0.1.2

### New features

- [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
  has a new `coefficients` argument for setting path coefficients with a
  named list (or named numeric vector), e.g.
  `coefficients = list(b_X_Y = 0.5, "Z -> Y" = 2)`. Names can be the
  coefficient names used in the script (`b_<parent>_<child>`) or the
  paths themselves (`"<parent> -> <child>"`). Paths not listed keep the
  default coefficient of 1, and a name that does not match a path in the
  DAG is an error.

### Documentation

- Each vignette explains the two ways to set path coefficients, and
  simulates data with both: the default coefficients of 1, which the
  rest of the vignette analyzes, and user-supplied coefficients, whose
  true effects are recovered by G-computation.

## dagon 0.1.1

### Documentation

- A pkgdown website, <https://bjklab.github.io/dagon/>, is built and
  deployed to GitHub Pages by a GitHub Actions workflow on each push to
  `main`.

- Five vignettes, one for each classic DAG structure, start from a DAG
  in *dagitty* and work through each *dagon* function: drawing the DAG
  with
  [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
  listing its paths with
  [`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
  simulating data with
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md),
  and estimating the effect with
  [`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md),
  [`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
  and Bayesian (*brms*) models, including Bayesian G-computation:

  - [`vignette("classic-mediator")`](https://bjklab.github.io/dagon/articles/classic-mediator.md):
    a single mediator.
  - [`vignette("classic-mediators")`](https://bjklab.github.io/dagon/articles/classic-mediators.md):
    multiple mediators.
  - [`vignette("classic-collider")`](https://bjklab.github.io/dagon/articles/classic-collider.md):
    a collider.
  - [`vignette("classic-m-bias")`](https://bjklab.github.io/dagon/articles/classic-m-bias.md):
    M-bias.
  - [`vignette("classic-mundlak")`](https://bjklab.github.io/dagon/articles/classic-mundlak.md):
    group-level confounding by an unobserved group trait, handled with
    the Mundlak device (the group mean of the exposure), following
    Chapter 7 of Bendixen & Purzycki (2026).

- Each vignette sets node positions in its DAG, so the exposure `X` is
  drawn on the left, the outcome `Y` on the right, and other variables
  in between.

- The vignettes’ *brms* fits are saved in `vignettes/brms-fits/` and
  reloaded when the vignettes are rebuilt. Stan runs again only if a
  model’s data, formula, prior or Stan code change.

- The README adds a group-level confounding (Mundlak) example to the
  classic DAG structures, links to the website, and shows its list of
  functions as a bulleted list.

### Minor improvements

- `DESCRIPTION` lists the website and issue tracker, and suggests
  *brms*, *cmdstanr* (from <https://stan-dev.r-universe.dev>), *knitr*
  and *rmarkdown* for the vignettes.

- A new test checks that the group-level confounding DAG has no valid
  adjustment set and that the Mundlak estimate recovers the true effect.

## dagon 0.1.0

- Initial version, with
  [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md),
  [`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md),
  [`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
  and
  [`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md).
