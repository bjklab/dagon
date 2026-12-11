# dagon

## Package Design

The *dagon* package is designed to help draw causal directed acyclic
graphs (DAGs) and simulate data from them, following the conventions of
[*The Data Analyst’s Guide to Cause and
Effect*](https://theissbendixen.com/dag-book/) (Bendixen & Purzycki,
2026) and [*Statistical
Rethinking*](https://doi.org/10.1201/9780429029608) (McElreath, 2020)
with its [*rethinking*](https://github.com/rmcelreath/rethinking)
package.

It includes:

- [`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
  which plots a DAG with observed variables as plain letters and
  unobserved (latent) variables as circled letters, on a blank white
  background, with node names such as `M_p_tp1` or `mu_p` drawn with
  subscripts and Greek letters
- [`plot_dag_effect()`](https://bjklab.github.io/dagon/reference/plot_dag_effect.md),
  which draws a DAG with an effect of the exposure on the outcome on the
  edges of its causal paths: blue for positive, red for negative, and
  wider for larger effects
  ([`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
  can do the same for any edges with its `edge_values` argument)
- [`format_node_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  and
  [`format_formula_label()`](https://bjklab.github.io/dagon/reference/format_node_label.md),
  which turn node names and model formulas into plotmath labels:
  underscores become subscripts (`M_p_t` is drawn as M_(p,t)), a
  trailing `p1` or `m1` in a subscript becomes +1 or −1 (`M_p_tp1` is
  drawn as M_(p,t+1)), and Greek letter names become Greek letters;
  [`format_node_html()`](https://bjklab.github.io/dagon/reference/format_node_label.md)
  makes the same labels as HTML, for tables
- [`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md),
  which writes an executable R script that simulates synthetic data from
  a DAG in topological order, with named path coefficients (1 by
  default, or set with a named list), Gaussian noise for continuous
  variables, [`plogis()`](https://rdrr.io/r/stats/Logistic.html) for
  binary variables, and Poisson counts with a log link
- [`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md),
  which writes an executable R script that estimates the average
  treatment effect of an exposure on a continuous, binary or count
  (Poisson) outcome by G-computation, adjusting for a minimal adjustment
  set from the DAG, with an optional bootstrapped confidence interval
  (Section 3.2)
- [`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md),
  which writes an executable R script that estimates the effect of a
  binary exposure on a continuous, binary or count outcome by inverse
  probability weighting, with stabilized or unstabilized weights from a
  propensity score model on a minimal adjustment set, a weighted
  marginal structural model, and an optional bootstrapped confidence
  interval (Section 3.1)
- [`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
  which lists every path between two variables in a DAG as a *gt* table,
  marking each path as open or closed either without adjustment or after
  conditioning on an adjustment set, with open paths highlighted and
  node names formatted with subscripts and Greek letters
  (`node_labels = TRUE`)
- [`save_gt_table()`](https://bjklab.github.io/dagon/reference/save_gt_table.md),
  which saves a *gt* table, such as one from
  [`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md),
  as png and as a pdf cropped to the table
- [`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md),
  which writes an R Markdown report for a DAG that works through all of
  the functions above, from drawing the DAG to simulating data with your
  path coefficients, binary and count nodes, and outcome type, and
  comparing frequentist and Bayesian (*brms*) estimates with the true
  effect

## Website

Documentation and articles: <https://bjklab.github.io/dagon/>

## Installation

``` r

# install.packages("devtools")
devtools::install_github("bjklab/dagon")
```

## Basic Example

``` r

library(dagon)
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
  seed = 16,
  outcome_type = "both"
)

# Print the generated R script text to console
cat(sim_code)

# Set path coefficients with a named list (unlisted paths stay at 1)
cat(dag_to_sim_script(dag_example, coefficients = list(b_X_Y = 0.5, "U -> Y" = 2)))
```

## G-Computation Example

``` r

library(dagon)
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
sim_code <- dag_to_sim_script(dag_gcomp, n = 10000, seed = 16, binary_nodes = "X")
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

library(dagon)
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

## Report Example

[`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
writes an R Markdown report that follows the vignettes’ workflow for any
DAG. By default it is saved to the working directory as
`dag_<date>_<time>.Rmd`; a path with a directory, such as
`"reports/confounder.Rmd"`, saves it there instead, creating the
directory if needed.

``` r

library(dagon)
library(dagitty)

dag_confounder <- dagitty('dag {
  X [exposure, pos="0,0"]
  Z [pos="1,1"]
  Y [outcome, pos="2,0"]

  Z -> X
  Z -> Y
  X -> Y
}')

# Write the report with user-supplied path coefficients (unlisted paths are 1)
report <- dag_to_report(dag_confounder,
                        coefficients = list(b_X_Y = 0.5, "Z -> Y" = 2),
                        report_filename = "reports/confounder.Rmd")

# Render it to HTML
rmarkdown::render(report)

# A binary outcome, with binary exposure and confounder: estimates are risk differences
dag_to_report(dag_confounder, binary_nodes = c("X", "Z"), outcome_type = "binary",
              report_filename = "reports/confounder_binary.Rmd")

# A count (Poisson) outcome: estimates are differences in mean counts. Effects on
# counts multiply, so smaller coefficients keep the counts realistic
dag_to_report(dag_confounder, outcome_type = "poisson",
              coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.3),
              report_filename = "reports/confounder_count.Rmd")

# Choose the Stan backend brms uses: "cmdstanr" (default), "stanli" or "rstan"
dag_to_report(dag_confounder, brms_backend = "stanli",
              report_filename = "reports/confounder_stanli.Rmd")
```

## Data Types

The adjustment set depends only on the DAG, but the size and scale of an
effect depend on whether its variables are continuous, binary or counts.
The article [One DAG, different data
types](https://bjklab.github.io/dagon/articles/data-types.html)
simulates one DAG with each type of outcome, using the same path
coefficients, and explains what changes: the scale of the effect, odds
ratios that move without confounding, coefficient sizes for counts, and
Poisson intervals that are too narrow.

## Classic DAG Structures

Five classic structures show why the adjustment set matters. In the
first four, the total effect of `X` on `Y` needs no adjustment, and
adjusting for the “obvious” extra variable gives a biased estimate. The
fifth, group-level confounding, needs adjustment for a variable that is
never measured. Each structure has its own
[article](https://bjklab.github.io/dagon/articles/) on the package
website, working from the DAG through simulation to frequentist and
Bayesian (*brms*) estimates. With every simulated path coefficient equal
to 1, the true total effect is the number of directed paths from `X` to
`Y`.

``` r

library(dagon)

mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
                        U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"
mundlak_dag   <- "dag { U [latent]; X [exposure]; Y [outcome];
                        U -> X; U -> Y; Z -> Y; X -> Y }"

# Simulate data from a DAG and estimate the total effect of X on Y
estimate_effect <- function(dag, method = emit_gcomputation_script) {
  env <- new.env()
  sim <- dag_to_sim_script(dag, n = 2000, binary_nodes = "X",
                           outcome_type = "continuous")
  eval(parse(text = sim), envir = env)
  eval(parse(text = method(dag, include_bootstrap = FALSE)), envir = env)
}
```

### Single Mediator

`X` affects `Y` directly and through `M`. Adjusting for `M` closes the
indirect path, leaving only the direct effect.

``` r

plot_dag_custom(mediator_dag)
dag_paths_table(mediator_dag)                          # both causal paths open
dag_paths_table(mediator_dag, adjustment_set = "M")    # indirect path closed
estimate_effect(mediator_dag)                          # true total effect: 2
```

### Multiple Mediators

`X` affects `Y` through `M1`, through `M2`, and directly. Each path gets
its own coefficient in the simulation script.

``` r

plot_dag_custom(mediators_dag)
cat(dag_to_sim_script(mediators_dag, n = 1000))       # b_X_M1, b_M1_Y, ...
dag_paths_table(mediators_dag, adjustment_set = c("M1", "M2"))  # only X -> Y open
estimate_effect(mediators_dag, emit_ipw_script)        # true total effect: 3
```

### Collider

`C` is caused by both `X` and `Y`. The path through `C` is closed until
`C` is adjusted for, which opens it.

``` r

plot_dag_custom(collider_dag)
dag_paths_table(collider_dag)                          # X -> C <- Y closed
dag_paths_table(collider_dag, adjustment_set = "C")    # X -> C <- Y opened
estimate_effect(collider_dag)                          # true total effect: 1
```

### M-Bias

`M` is a collider between unobserved causes of `X` (`U1`) and of `Y`
(`U2`), drawn as circled letters. `M` can look like a confounder, but
the minimal adjustment set is empty, and adjusting for `M` opens
`X <- U1 -> M <- U2 -> Y`.

``` r

plot_dag_custom(m_bias_dag)
dag_paths_table(m_bias_dag, adjusted = TRUE)           # minimal set: (none needed)
dag_paths_table(m_bias_dag, adjustment_set = "M")      # M-bias path opened
estimate_effect(m_bias_dag)                            # true total effect: 1
```

### Group-Level Confounding (Mundlak Machine)

Individuals are nested in groups, and an unobserved group-level trait
`U` causes both `X` and `Y`; `Z` is an observed group-level cause of `Y`
(Bendixen & Purzycki, 2026, Chapter 7). The backdoor path `X <- U -> Y`
stays open after adjusting for `Z`, and because `U` is latent, no valid
adjustment set exists.

``` r

plot_dag_custom(mundlak_dag)
dag_paths_table(mundlak_dag, adjustment_set = "Z")     # X <- U -> Y still open
dag_paths_table(mundlak_dag, adjusted = TRUE)          # warns: no valid adjustment set
```

`U` is constant within each group, so its effect on `X` is carried by
the group mean of `X`. Adding that group mean (`Xbar`) to the model is
the Mundlak device. It closes the backdoor path in the same way as group
fixed effects, while still allowing group-level covariates like `Z`.
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
simulates independent rows, so the grouped data are simulated by hand.

``` r

set.seed(16)
n_groups <- 30
n        <- 1500
G <- sample(seq_len(n_groups), n, replace = TRUE)  # group membership
U <- rnorm(n_groups)                               # unobserved group trait
Z <- rnorm(n_groups)                               # observed group trait
d <- data.frame(G = G, Z = Z[G])
d$X    <- rnorm(n, U[G])                           # b_U_X = 1
d$Y    <- rnorm(n, d$X + U[G] + d$Z)               # b_X_Y = b_U_Y = b_Z_Y = 1
d$Xbar <- ave(d$X, d$G)                            # group mean of X

coef(lm(Y ~ X + Z, data = d))[["X"]]               # naive: biased upward (~1.4)
coef(lm(Y ~ X + factor(G), data = d))[["X"]]       # fixed effects: ~1, but no Z
coef(lm(Y ~ X + Xbar + Z, data = d))[["X"]]        # Mundlak: ~1, with Z
# A multilevel Mundlak model adds a group random intercept, e.g.
# lme4::lmer(Y ~ X + Xbar + Z + (1 | G), data = d)
```

## Extended Workflow

``` r

#' load libraries
library(dagon)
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
sim <- dag_to_sim_script(dag, n = 1e4, seed = 16, binary_nodes = "Z")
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
