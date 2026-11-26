dagwood
================

## Package Design

The *dagwood* package is designed to help draw causal directed acyclic
graphs (DAGs) and simulate data from them, following the conventions of
[*The Data Analyst’s Guide to Cause and
Effect*](https://theissbendixen.com/dag-book/) (Bendixen & Purzycki,
2026) and [*Statistical
Rethinking*](https://doi.org/10.1201/9780429029608) (McElreath, 2020)
with its [*rethinking*](https://github.com/rmcelreath/rethinking)
package.

It includes:\
\+ `plot_dag_custom()`, which plots a DAG with observed variables as
plain letters and unobserved (latent) variables as circled letters, on a
blank white background + `dag_to_sim_script()`, which writes an
executable R script that simulates synthetic data from a DAG in
topological order, with named path coefficients, Gaussian noise for
continuous variables, and `plogis()` for binary variables +
`emit_gcomputation_script()`, which writes an executable R script that
estimates the average treatment effect of an exposure on an outcome by
G-computation, adjusting for a minimal adjustment set from the DAG, with
an optional bootstrapped confidence interval (Section 3.2) +
`emit_ipw_script()`, which writes an executable R script that estimates
the effect of a binary exposure on an outcome by inverse probability
weighting, with stabilized or unstabilized weights from a propensity
score model on a minimal adjustment set, a weighted marginal structural
model, and an optional bootstrapped confidence interval (Section 3.1) +
`dag_paths_table()`, which lists every path between two variables in a
DAG as a *gt* table, marking each path as open or closed either without
adjustment or after conditioning on an adjustment set, with open paths
highlighted

## Installation

``` r
# install.packages("devtools")
devtools::install_github("bjklab/dagwood")
```

## Basic Example

``` r
library(dagwood)
library(dagitty)

# 1. Define DAG with dagitty syntax (declaring U as unobserved/latent)
dag_example <- dagitty("dag {
  U [latent]
  X [exposure]
  Y [outcome]

  U -> X
  U -> Y
  X -> Y
}")

# 2. Plot with Function 1:
# - Blank white background
# - X and Y shown as plain letters
# - U shown as a circled letter
p <- plot_dag_custom(dag_example)
print(p)

# 3. Generate simulation script with Function 2:
sim_code <- dag_to_sim_script(
  dag = dag_example,
  n = 10000,
  seed = 1747,
  outcome_type = "both"
)

# Print the generated R script text to console
cat(sim_code)
```

## G-Computation Example

``` r
library(dagwood)
library(dagitty)

# A DAG in which Z confounds the effect of X on Y
dag_gcomp <- dagitty("dag {
  X [exposure]
  Y [outcome]

  Z -> X
  Z -> Y
  X -> Y
}")

# Simulate data `d` from the DAG (binary exposure, both outcome formulations)
sim_code <- dag_to_sim_script(dag_gcomp, n = 10000, seed = 1747, binary_nodes = "X")
eval(parse(text = sim_code))

# Estimate the effect of X on the continuous outcome (true effect: b_X_Y = 1)
gcomp_code <- emit_gcomputation_script(dag_gcomp, outcome_column = "Y_cont")
cat(gcomp_code)
eval(parse(text = gcomp_code))

# Estimate the effect of X on the binary outcome (a risk difference)
gcomp_bin <- emit_gcomputation_script(dag_gcomp, outcome_column = "Y_bin",
                                      is_binary_outcome = TRUE)
eval(parse(text = gcomp_bin))
```

## IPW Example

``` r
# Using `dag_gcomp` and the simulated data `d` from the G-computation example

# Estimate the effect of X on the continuous outcome with stabilized weights
# (true effect: b_X_Y = 1)
ipw_code <- emit_ipw_script(dag_gcomp, outcome_column = "Y_cont")
cat(ipw_code)
eval(parse(text = ipw_code))

# Unstabilized weights
eval(parse(text = emit_ipw_script(dag_gcomp, outcome_column = "Y_cont",
                                  stabilized = FALSE)))

# Binary outcome: the estimate is a marginal log odds ratio
ipw_bin <- emit_ipw_script(dag_gcomp, outcome_column = "Y_bin",
                           is_binary_outcome = TRUE)
eval(parse(text = ipw_bin))
exp(ipw_estimate)  # marginal odds ratio
```

## Paths Table Example

``` r
library(dagwood)
library(dagitty)

# A DAG with a confounder (Z), a mediator (M), and a collider (C)
dag_paths <- dagitty("dag {
  X [exposure]
  Y [outcome]

  Z -> X
  Z -> Y
  X -> M -> Y
  X -> C <- Y
}")

# Open paths without an adjustment set: the backdoor path X <- Z -> Y is open
dag_paths_table(dag_paths)

# Open paths with the minimal adjustment set ({Z}): only the causal path is open
dag_paths_table(dag_paths, adjusted = TRUE)

# Open paths with a chosen adjustment set: conditioning on the collider C
# opens X -> C <- Y, and conditioning on the mediator M closes X -> M -> Y
dag_paths_table(dag_paths, adjustment_set = c("Z", "M", "C"))
```

## Extended Workflow

``` r
#' load libraries
library(dagwood)
library(dagitty)

#' specify a DAG with a latent confounder
dag <- dagitty("dag {
  U [latent]
  X [exposure]
  Y [outcome]
  U -> X
  U -> Y
  X -> M -> Y
  Z -> X
}")

#' plot the DAG: observed letters, circled latent nodes
plot_dag_custom(dag)

#' generate a simulation script, treating Z as binary
sim <- dag_to_sim_script(dag, n = 1e4, seed = 1747, binary_nodes = "Z")
cat(sim)

#' save the script, or run it to create the data frame `d`
writeLines(sim, "simulate_dag.R")
eval(parse(text = sim))
head(d)
```

## References

- Bendixen T, Purzycki BG (2026). *The Data Analyst’s Guide to Cause and
  Effect*, 1st edition. Sage. Companion website:
  <https://theissbendixen.com/dag-book/>
- McElreath R (2020). *Statistical Rethinking: A Bayesian Course with
  Examples in R and Stan*, 2nd edition. Chapman and Hall/CRC.
  <https://doi.org/10.1201/9780429029608>; companion R package
  *rethinking*: <https://github.com/rmcelreath/rethinking>
