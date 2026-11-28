# Plot DAG with Observed Letters and Circled Latent Nodes

Draws a causal directed acyclic graph (DAG) in the style of "The Data
Analyst's Guide to Cause and Effect": observed variables are shown as
plain bold letters, and unobserved (latent) variables are shown as bold
letters enclosed in an open circle. Axes, grid lines, and other chart
decoration are removed, leaving a blank white background.

## Usage

``` r
plot_dag_custom(dag, layout = "auto", node_size = 9, text_size = 4.5)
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

  Numeric. Size of the circle drawn for unobserved (latent) nodes.

- text_size:

  Numeric. Font size for node labels.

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

```
