# Package index

## Draw a DAG

Plot a DAG with observed variables as plain letters and latent variables
as circled letters, with node names drawn with subscripts and Greek
letters.

- [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  : Plot DAG with Observed Letters and Circled Latent Nodes
- [`plot_dag_effect()`](https://bjklab.github.io/dagon/reference/plot_dag_effect.md)
  : Plot a DAG with an effect drawn on its causal paths
- [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  [`format_formula_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  [`format_node_html()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  : Format DAG node names as plotmath labels

## Find open and closed paths

List every path between two variables, and whether it is open without
adjustment or after conditioning on an adjustment set.

- [`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md)
  : Tabulate Open and Closed Paths in a DAG as a 'gt' Table
- [`save_gt_table()`](https://bjklab.github.io/dagon/reference/save_gt_table.md)
  : Save a gt table as png and pdf

## Simulate data from a DAG

Write an R script that simulates synthetic data from a DAG in
topological order, with named path coefficients.

- [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
  : Generate Simulation Script Text from a DAG

## Estimate causal effects

Write R scripts that estimate the effect of an exposure on an outcome by
G-computation or inverse probability weighting, adjusting for a minimal
adjustment set from the DAG.

- [`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md)
  : Generate G-Computation Estimation Script from a DAG
- [`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
  : Generate IPW Estimation Script from a DAG

## Write a report

Write an R Markdown report that works through a DAG with every dagon
function, from drawing it to frequentist and Bayesian estimates of the
effect.

- [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
  : Generate an R Markdown Report from a DAG
