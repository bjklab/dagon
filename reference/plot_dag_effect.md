# Plot a DAG with an effect drawn on its causal paths

Draws the DAG with
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
with every edge on a causal (directed) path from the exposure to the
outcome coloured and sized by an effect of the exposure on the outcome,
such as a true effect or an estimate: blue for a positive effect, red
for a negative one, and wider for a larger effect. Other edges are drawn
thin and grey.
[`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
reports use it to compare the true effect with Bayesian estimates.

## Usage

``` r
plot_dag_effect(
  dag,
  effect,
  exposure = NULL,
  outcome = NULL,
  edge_max = NULL,
  ...
)
```

## Arguments

- dag:

  An object of class `dagitty`, or a character string specifying a DAG
  in dagitty syntax.

- effect:

  A single number: the effect of the exposure on the outcome.

- exposure, outcome:

  Names of the exposure and outcome. Default to the variables marked
  `[exposure]` and `[outcome]` in the DAG.

- edge_max:

  The size of effect drawn with the widest edges. Defaults to
  `abs(effect)`. Give several plots the same `edge_max` to draw their
  effects on the same scale.

- ...:

  Passed to
  [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
  e.g. `node_labels` or `text_size`.

## Value

A `ggplot` object. Add a title with
[`ggplot2::labs()`](https://ggplot2.tidyverse.org/reference/labs.html).

## See also

[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
whose `edge_values` argument this uses.

## Examples

``` r
dag <- dagitty::dagitty('dag {
  X [exposure, pos="0,0"]
  M [pos="1,1"]
  Z [pos="1,-1"]
  Y [outcome, pos="2,0"]
  X -> M -> Y
  X -> Y
  Z -> X
  Z -> Y
}')

# The causal paths X -> Y and X -> M -> Y carry the effect; Z's are grey
plot_dag_effect(dag, effect = 1.5)


# Two effects on one scale, with patchwork
if (requireNamespace("patchwork", quietly = TRUE)) {
  library(patchwork)
  plot_dag_effect(dag, 1.5, edge_max = 2) + ggplot2::labs(title = "True effect") +
    plot_dag_effect(dag, -0.5, edge_max = 2) + ggplot2::labs(title = "Estimate") +
    plot_layout(ncol = 1)
}

```
