# Tabulate Open and Closed Paths in a DAG as a 'gt' Table

Lists every path between two variables in a DAG, ignoring edge
direction, and marks each path as open or closed, either without
adjustment or after conditioning on an adjustment set. Open paths are
highlighted in red italics. Paths are found with
[`dagitty::paths()`](https://rdrr.io/pkg/dagitty/man/paths.html), and
the table is built with the 'gt' package.

## Usage

``` r
dag_paths_table(
  dag,
  from = NULL,
  to = NULL,
  adjusted = FALSE,
  adjustment_set = NULL,
  path_label = NULL,
  node_labels = TRUE
)
```

## Arguments

- dag:

  A `dagitty` object, or a character string specifying a DAG in dagitty
  syntax.

- from:

  Character string naming the variable that paths start from, usually
  the exposure. If `NULL`, the first variable marked `[exposure]` in the
  DAG is used.

- to:

  Character string naming the variable that paths end at, usually the
  outcome. If `NULL`, the first variable marked `[outcome]` in the DAG
  is used.

- adjusted:

  Logical. If `FALSE` (the default), paths are shown without adjustment.
  If `TRUE`, paths are shown after conditioning on `adjustment_set`.

- adjustment_set:

  Character vector of variables to condition on. Used only when
  `adjusted = TRUE`; supplying it sets `adjusted = TRUE`. If `NULL` with
  `adjusted = TRUE`, the first minimal adjustment set from
  [`dagitty::adjustmentSets()`](https://rdrr.io/pkg/dagitty/man/adjustmentSets.html)
  is used.

- path_label:

  Column label for the paths column, which may use Markdown. If `NULL`,
  it is `"Paths <from> -> <to>"`.

- node_labels:

  Logical. If `TRUE` (the default), node names in the paths, the default
  column label and the source note are formatted with
  [`format_node_html()`](https://bjklab.github.io/dagon/reference/format_node_label.md),
  the HTML version of the labels that
  [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  draws: `M_p_tp1` is shown as M with the subscript p,t+1 and `mu` as
  the Greek letter, and the arrows in paths are drawn as arrows. The
  formatting shows in HTML output, such as the RStudio viewer, R
  Markdown reports and
  [`save_gt_table()`](https://bjklab.github.io/dagon/reference/save_gt_table.md).
  If `FALSE`, node names are shown as they are written in the DAG.

## Value

A `gt_tbl` object with columns `paths` and `open` (labelled "Status",
with values `"Open"` or `"Closed"`), and a source note stating the
adjustment set used.

## Details

Without adjustment, a path is open unless it passes through a collider.
With adjustment, conditioning on a variable closes the paths that pass
through it as a non-collider, and opens paths through colliders that are
in the adjustment set or have a descendant in it. A good adjustment set
leaves the causal (directed) paths from `from` to `to` open and closes
every backdoor path.

## References

Bendixen T, Purzycki BG (2026). *The Data Analyst's Guide to Cause and
Effect*, 1st edition. Sage. Companion website:
<https://theissbendixen.com/dag-book/>

McElreath R (2020). *Statistical Rethinking: A Bayesian Course with
Examples in R and Stan*, 2nd edition. Chapman and Hall/CRC.
[doi:10.1201/9780429029608](https://doi.org/10.1201/9780429029608) .
Companion R package 'rethinking':
<https://github.com/rmcelreath/rethinking>

## See also

[`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md)
and
[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md),
which adjust for the same minimal adjustment set.

## Examples

``` r
dag <- dagitty::dagitty("dag {
  X [exposure]
  Y [outcome]

  Z -> X
  Z -> Y
  X -> M -> Y
  X -> C <- Y
}")

# Open paths without adjustment: the backdoor path through Z is open
dag_paths_table(dag)


  

Paths X → Y
```
