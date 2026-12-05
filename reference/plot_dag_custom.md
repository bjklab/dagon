# Plot DAG with Observed Letters and Circled Latent Nodes

Draws a causal directed acyclic graph (DAG) in the style of "The Data
Analyst's Guide to Cause and Effect": observed variables are shown as
plain bold letters, and unobserved (latent) variables are shown as bold
letters enclosed in an open circle. Axes, grid lines, and other chart
decoration are removed, leaving a blank white background.

## Usage

``` r
plot_dag_custom(
  dag,
  layout = "auto",
  node_size = 9,
  text_size = 4.5,
  node_labels = TRUE,
  edge_values = NULL,
  edge_max = NULL,
  expand = 0.1
)
```

## Arguments

- dag:

  An object of class `dagitty`, or a character string specifying a DAG
  in dagitty syntax (e.g. `"dag { X -> Y }"`). Latent variables are
  declared with the `[latent]` attribute (e.g.
  `"dag { U [latent]; U -> X }"`).

- layout:

  Character string specifying the layout algorithm passed to
  [`ggdag::tidy_dagitty()`](https://r-causal.github.io/ggdag/reference/tidy_dagitty.html)
  (e.g. `"auto"`, `"circle"`, `"sugiyama"`). If the DAG already has
  coordinates, they are used.

- node_size:

  Numeric. The smallest size of the circle drawn for unobserved (latent)
  nodes. A circle grows to fit a wider label, such as one with several
  subscripts, up to twice this size; a label too wide even for that is
  drawn smaller to fit.

- text_size:

  Numeric. Font size for node labels.

- node_labels:

  How to label the nodes:

  - `TRUE` (the default): node names are formatted with
    [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md),
    so underscores become subscripts (`M_p_t` is drawn as \\M\_{p,t}\\),
    a trailing `p1` or `m1` in a subscript becomes `+1` or `-1`
    (`M_p_tp1` is drawn as \\M\_{p,t+1}\\), and Greek letter names are
    drawn as Greek letters (`mu_p_t` is drawn as \\\mu\_{p,t}\\). Labels
    set with the `labels` argument of
    [`ggdag::dagify()`](https://r-causal.github.io/ggdag/reference/dagify.html)
    are used instead for the nodes they name, read as plotmath.

  - `FALSE`: node names are drawn as they are written.

  - A named character vector of
    [plotmath](https://rdrr.io/r/grDevices/plotmath.html) expressions,
    such as `c(M_p_t = "M[list(p, t)]", Y = "bar(Y)")`, for the nodes it
    names; other nodes are formatted as with `TRUE`.

  A label that is not a valid plotmath expression is drawn as plain
  text.

- edge_values:

  Optional named numeric vector of values for some edges, such as
  effects or path coefficients. Names are paths (`"X -> Y"`) or
  coefficient names (`b_X_Y`), as in the `coefficients` argument of
  [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).
  Each named edge is drawn blue if its value is positive and red if it
  is negative, with a width that grows with the size of the value; the
  other edges are drawn thin and grey. With the default `NULL`, all
  edges are drawn black.
  [`plot_dag_effect()`](https://bjklab.github.io/dagon/reference/plot_dag_effect.md)
  uses this to draw an effect on the causal paths from an exposure to an
  outcome.

- edge_max:

  The size of value drawn with the widest edge. Defaults to the largest
  absolute value in `edge_values`. Give the same `edge_max` to several
  plots to draw their edges on the same scale.

- expand:

  Space added around the nodes, as a fraction of the range of the node
  positions, so that labels at the edges are not cut off: one number for
  both axes, or `c(x, y)`. Passed to
  [`ggdag::expand_plot()`](https://r-causal.github.io/ggdag/reference/expand_plot.html).
  Defaults to 0.1 (10% on each side).

## Value

A `ggplot` object displaying the DAG on a blank white background.

## References

Bendixen T, Purzycki BG (2026). *The Data Analyst's Guide to Cause and
Effect*, 1st edition. Sage. Companion website:
<https://theissbendixen.com/dag-book/>

McElreath R (2020). *Statistical Rethinking: A Bayesian Course with
Examples in R and Stan*, 2nd edition. Chapman and Hall/CRC.
[doi:10.1201/9780429029608](https://doi.org/10.1201/9780429029608) .
Companion R package 'rethinking':
<https://github.com/rmcelreath/rethinking>

## Examples

``` r
# 1. Define DAG with dagitty syntax (declaring U as unobserved/latent)
dag_example <- dagitty::dagitty("dag {
  U [latent]
  X [exposure]
  Y [outcome]

  U -> X
  U -> Y
  X -> Y
}")

# 2. Plot the DAG:
# - Blank white background
# - X and Y shown as plain letters
# - U shown as a circled letter
p <- plot_dag_custom(dag_example)
print(p)


# A DAG can also be supplied as a string
plot_dag_custom("dag { A -> B -> C; A -> C }", layout = "circle")


# --- More example DAGs ---
mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
                        U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"

# Single mediator: X affects Y directly and through M
plot_dag_custom(mediator_dag)


# Multiple mediators: X affects Y through M1, through M2, and directly
plot_dag_custom(mediators_dag)


# Collider: C is caused by both X and Y
plot_dag_custom(collider_dag)


# M-bias: M is a collider between unobserved causes of X (U1) and of Y (U2),
# which are drawn as circled letters
plot_dag_custom(m_bias_dag)


# Subscripts, time offsets and Greek letters in node names
panel_dag <- dagitty::dagitty('dag {
  X_p_t [exposure, pos="0,0"]
  mu_p [latent, pos="1,1"]
  M_p_tp1 [pos="1,0"]
  Y_p_tp2 [outcome, pos="2,0"]
  X_p_t -> M_p_tp1 -> Y_p_tp2
  mu_p -> X_p_t
  mu_p -> Y_p_tp2
}')
plot_dag_custom(panel_dag)


# Custom plotmath labels for some nodes
plot_dag_custom(panel_dag, node_labels = c(mu_p = "bar(mu)[p]"))


# Node names exactly as written
plot_dag_custom(panel_dag, node_labels = FALSE)


# Edges coloured and sized by path coefficients
plot_dag_custom(mediator_dag,
                edge_values = c("X -> M" = 0.5, "M -> Y" = 2, "X -> Y" = -1))

```
