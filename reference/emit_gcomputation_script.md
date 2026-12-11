# Generate G-Computation Estimation Script from a DAG

Writes an executable R script that estimates the marginal average
treatment effect (ATE) of an exposure on an outcome by G-computation,
following Section 3.2 of "The Data Analyst's Guide to Cause and Effect"
(Bendixen & Purzycki, 2026; <https://theissbendixen.com/dag-book/>).

## Usage

``` r
emit_gcomputation_script(
  dag,
  exposure = NULL,
  outcome = NULL,
  outcome_column = NULL,
  is_binary_outcome = FALSE,
  include_bootstrap = TRUE,
  n_bootstrap = 100,
  outcome_type = NULL
)
```

## Arguments

- dag:

  A `dagitty` object, or a character string specifying a DAG in dagitty
  syntax.

- exposure:

  Character string naming the exposure. If `NULL`, the first variable
  marked `[exposure]` in the DAG is used.

- outcome:

  Character string naming the outcome. If `NULL`, the first variable
  marked `[outcome]` in the DAG is used.

- outcome_column:

  Character string naming the outcome's column in `d`, if it differs
  from `outcome`. Use this with data from
  `dag_to_sim_script(outcome_type = "both")`, which names the outcome
  columns `<outcome>_cont` and `<outcome>_bin`. If `NULL` (the default),
  `outcome` is used.

- is_binary_outcome:

  Logical. If `TRUE`, the outcome model is a logistic regression
  ([`glm()`](https://rdrr.io/r/stats/glm.html) with `family = binomial`)
  and predictions are on the probability scale, so the ATE is a risk
  difference. If `FALSE`, the outcome model is a linear regression
  ([`lm()`](https://rdrr.io/r/stats/lm.html)), unless `outcome_type`
  says otherwise. The same as `outcome_type = "binary"`.

- include_bootstrap:

  Logical. If `TRUE`, the script also computes a bootstrapped confidence
  interval with the 'boot' package.

- n_bootstrap:

  Number of bootstrap replicates (default: 100, as in the book).

- outcome_type:

  One of `"continuous"`, `"binary"` or `"poisson"` (a count). With
  `"poisson"`, the outcome model is a Poisson regression
  ([`glm()`](https://rdrr.io/r/stats/glm.html) with `family = poisson`)
  and predictions are mean counts, so the ATE is a difference in mean
  counts. If `NULL` (the default), `is_binary_outcome` decides between
  `"binary"` and `"continuous"`.

## Value

A single character string containing the executable R estimation script.
Use [`cat()`](https://rdrr.io/r/base/cat.html) to print it,
[`writeLines()`](https://rdrr.io/r/base/writeLines.html) to save it, or
`eval(parse(text = ...))` to run it.

## Details

The script fits an outcome model on the exposure plus a minimal
adjustment set found by
[`dagitty::adjustmentSets()`](https://rdrr.io/pkg/dagitty/man/adjustmentSets.html),
predicts each unit's potential outcomes with the exposure set to 1 and
to 0, and averages the difference. With `include_bootstrap = TRUE`, it
also computes a non-parametric bootstrap confidence interval with
[`boot::boot()`](https://rdrr.io/pkg/boot/man/boot.html) and
[`boot::boot.ci()`](https://rdrr.io/pkg/boot/man/boot.ci.html) (Section
3.2.1).

The generated script expects a data frame named `d` holding the
exposure, the outcome, and the adjustment variables, such as the one
created by running a script from
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md).
The contrast compares exposure values of 1 and 0, which suits a binary
exposure (for a continuous exposure it is the effect of a one-unit
change from 0).

If several minimal adjustment sets exist, the first is used and the
others are listed in the script's header. If no valid adjustment set
exists (for example, when a latent variable confounds the exposure and
outcome), a warning is given and the script is written without
adjustment, with a header comment noting that its estimate is
confounded.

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

[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
to simulate data `d` from the same DAG.

## Examples

``` r
library(dagitty)

# Define DAG
dag <- dagitty("dag {
  Z -> X
  Z -> Y
  X -> Y
  X [exposure]
  Y [outcome]
}")

# 1. Emit G-computation code
cat(emit_gcomputation_script(dag, is_binary_outcome = FALSE))
#> # ==========================================================================
#> # G-Computation Causal Effect Estimation
#> # Conventions from Section 3.2 of 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> # Focal Exposure: X | Focal Outcome: Y
#> # Adjustment Set: Z
#> 
#> # --- 1. Point Estimation via Potential Outcomes ---
#> outcome_model <- lm(Y ~ X + Z, data = d)
#> d$EX1 <- predict(outcome_model, newdata = transform(d, X = 1))
#> d$EX0 <- predict(outcome_model, newdata = transform(d, X = 0))
#> ate_point_estimate <- with(d, mean(EX1) - mean(EX0))
#> cat('Estimated Marginal ATE (G-computation):', ate_point_estimate, '\n')
#> 
#> # --- 2. Bootstrapped Confidence Interval (Section 3.2.1) ---
#> library(boot)
#> n_bootstrap <- 100
#> 
#> bootstrap_gcomp <- function(data, indices) {
#>   d_boot <- data[indices, ]
#>   model <- lm(Y ~ X + Z, data = d_boot)
#>   d_boot$EX1 <- predict(model, newdata = transform(d_boot, X = 1))
#>   d_boot$EX0 <- predict(model, newdata = transform(d_boot, X = 0))
#>   return(with(d_boot, mean(EX1) - mean(EX0)))
#> }
#> 
#> boot_res <- boot(data = d, statistic = bootstrap_gcomp, R = n_bootstrap)
#> boot_ci_res <- boot.ci(boot_res, type = 'norm')
#> print(boot_ci_res)

# 2. Emit IPW code (with stabilized weights)
cat(emit_ipw_script(dag, stabilized = TRUE, is_binary_outcome = FALSE))
#> # ==========================================================================
#> # Inverse Probability Weighting (IPW) Estimation
#> # Conventions from Section 3.1 of 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> # Focal Exposure: X | Focal Outcome: Y
#> # Confounders to Balance: Z
#> 
#> # --- 1. Propensity Score and Weight Calculation ---
#> # Stabilized weights: numerator modeled unconditionally (Section 3.1)
#> treatment_model <- glm(X ~ Z, data = d, family = binomial)
#> d$pX <- predict(treatment_model, type = 'response')
#> numerator_model <- glm(X ~ 1, data = d, family = binomial)
#> d$pnX <- predict(numerator_model, type = 'response')
#> d$sw <- with(d, ifelse(X == 1, pnX / pX, (1 - pnX) / (1 - pX)))
#> 
#> # --- 2. Weighted Marginal Structural Model ---
#> # (model-based standard errors ignore weight estimation; see bootstrap below)
#> msm_fit <- lm(Y ~ X, data = d, weights = sw)
#> summary(msm_fit)
#> ipw_estimate <- coef(msm_fit)[['X']]
#> cat('Estimated average treatment effect (IPW):', ipw_estimate, '\n')
#> 
#> # --- 3. Bootstrapping IPW (Section 3.1.1) ---
#> library(boot)
#> n_bootstrap <- 100
#> 
#> bootstrap_ipw <- function(data, indices) {
#>   d_boot <- data[indices, ]
#>   treatment_model <- glm(X ~ Z, data = d_boot, family = binomial)
#>   d_boot$pX <- predict(treatment_model, type = 'response')
#>   numerator_model <- glm(X ~ 1, data = d_boot, family = binomial)
#>   d_boot$pnX <- predict(numerator_model, type = 'response')
#>   d_boot$w_boot <- with(d_boot, ifelse(X == 1, pnX / pX, (1 - pnX) / (1 - pX)))
#>   fit <- lm(Y ~ X, data = d_boot, weights = w_boot)
#>   return(coef(fit)[['X']])
#> }
#> 
#> boot_res <- boot(data = d, statistic = bootstrap_ipw, R = n_bootstrap)
#> boot_ci_res <- boot.ci(boot_res, type = 'norm')
#> print(boot_ci_res)

# Simulate data from the DAG, then estimate the effect of X on Y
# (the true effect is b_X_Y = 1)
gcomp_code <- emit_gcomputation_script(dag, include_bootstrap = FALSE)
env <- new.env()
sim_code <- dag_to_sim_script(dag, n = 1000, binary_nodes = "X",
                              outcome_type = "continuous")
eval(parse(text = sim_code), envir = env)
#>            Z X          Y
#> 1  0.4764134 1  1.5653862
#> 2 -0.1253800 1 -0.4070983
#> 3  1.0962162 1  2.8484306
#> 4 -1.4442290 0 -1.6149293
#> 5  1.1478293 1  3.5909669
#> 6 -0.4684120 1  1.0787151
eval(parse(text = gcomp_code), envir = env)
#> Estimated Marginal ATE (G-computation): 0.9684254 

# Binary outcome with a bootstrapped confidence interval
cat(emit_gcomputation_script(dag, is_binary_outcome = TRUE))
#> # ==========================================================================
#> # G-Computation Causal Effect Estimation
#> # Conventions from Section 3.2 of 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> # Focal Exposure: X | Focal Outcome: Y
#> # Adjustment Set: Z
#> 
#> # --- 1. Point Estimation via Potential Outcomes ---
#> outcome_model <- glm(Y ~ X + Z, data = d, family = binomial)
#> d$EX1 <- predict(outcome_model, newdata = transform(d, X = 1), type = "response")
#> d$EX0 <- predict(outcome_model, newdata = transform(d, X = 0), type = "response")
#> ate_point_estimate <- with(d, mean(EX1) - mean(EX0))
#> cat('Estimated Marginal ATE (G-computation):', ate_point_estimate, '\n')
#> 
#> # --- 2. Bootstrapped Confidence Interval (Section 3.2.1) ---
#> library(boot)
#> n_bootstrap <- 100
#> 
#> bootstrap_gcomp <- function(data, indices) {
#>   d_boot <- data[indices, ]
#>   model <- glm(Y ~ X + Z, data = d_boot, family = binomial)
#>   d_boot$EX1 <- predict(model, newdata = transform(d_boot, X = 1), type = "response")
#>   d_boot$EX0 <- predict(model, newdata = transform(d_boot, X = 0), type = "response")
#>   return(with(d_boot, mean(EX1) - mean(EX0)))
#> }
#> 
#> boot_res <- boot(data = d, statistic = bootstrap_gcomp, R = n_bootstrap)
#> boot_ci_res <- boot.ci(boot_res, type = 'norm')
#> print(boot_ci_res)

# Count outcome: the ATE is a difference in mean counts
cat(emit_gcomputation_script(dag, outcome_type = "poisson"))
#> # ==========================================================================
#> # G-Computation Causal Effect Estimation
#> # Conventions from Section 3.2 of 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> # Focal Exposure: X | Focal Outcome: Y
#> # Adjustment Set: Z
#> 
#> # --- 1. Point Estimation via Potential Outcomes ---
#> outcome_model <- glm(Y ~ X + Z, data = d, family = poisson)
#> d$EX1 <- predict(outcome_model, newdata = transform(d, X = 1), type = "response")
#> d$EX0 <- predict(outcome_model, newdata = transform(d, X = 0), type = "response")
#> ate_point_estimate <- with(d, mean(EX1) - mean(EX0))
#> cat('Estimated Marginal ATE (G-computation):', ate_point_estimate, '\n')
#> 
#> # --- 2. Bootstrapped Confidence Interval (Section 3.2.1) ---
#> library(boot)
#> n_bootstrap <- 100
#> 
#> bootstrap_gcomp <- function(data, indices) {
#>   d_boot <- data[indices, ]
#>   model <- glm(Y ~ X + Z, data = d_boot, family = poisson)
#>   d_boot$EX1 <- predict(model, newdata = transform(d_boot, X = 1), type = "response")
#>   d_boot$EX0 <- predict(model, newdata = transform(d_boot, X = 0), type = "response")
#>   return(with(d_boot, mean(EX1) - mean(EX0)))
#> }
#> 
#> boot_res <- boot(data = d, statistic = bootstrap_gcomp, R = n_bootstrap)
#> boot_ci_res <- boot.ci(boot_res, type = 'norm')
#> print(boot_ci_res)

# --- More example DAGs ---
mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
                        U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"

# All path coefficients in simulated data are 1, so the true total effect of
# X on Y equals the number of directed paths from X to Y
estimate_gcomp <- function(dag) {
  env <- new.env()
  sim <- dag_to_sim_script(dag, n = 2000, binary_nodes = "X",
                           outcome_type = "continuous")
  eval(parse(text = sim), envir = env)
  eval(parse(text = emit_gcomputation_script(dag, include_bootstrap = FALSE)), envir = env)
  env$ate_point_estimate
}

# Single mediator: no adjustment is needed for the total effect (true: 2);
# adjusting for M would remove the indirect path through M
cat(emit_gcomputation_script(mediator_dag, include_bootstrap = FALSE))
#> # ==========================================================================
#> # G-Computation Causal Effect Estimation
#> # Conventions from Section 3.2 of 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> # Focal Exposure: X | Focal Outcome: Y
#> # Adjustment Set: (None needed)
#> 
#> # --- 1. Point Estimation via Potential Outcomes ---
#> outcome_model <- lm(Y ~ X, data = d)
#> d$EX1 <- predict(outcome_model, newdata = transform(d, X = 1))
#> d$EX0 <- predict(outcome_model, newdata = transform(d, X = 0))
#> ate_point_estimate <- with(d, mean(EX1) - mean(EX0))
#> cat('Estimated Marginal ATE (G-computation):', ate_point_estimate, '\n')
estimate_gcomp(mediator_dag)
#> Estimated Marginal ATE (G-computation): 2.0708 
#> [1] 2.0708

# Multiple mediators: total effect through M1, M2, and directly (true: 3)
estimate_gcomp(mediators_dag)
#> Estimated Marginal ATE (G-computation): 3.096227 
#> [1] 3.096227

# Collider: C is not adjusted for (true: 1)
estimate_gcomp(collider_dag)
#> Estimated Marginal ATE (G-computation): 1.026487 
#> [1] 1.026487

# M-bias: M is not in the adjustment set, because adjusting for it would open
# the path X <- U1 -> M <- U2 -> Y (true: 1)
estimate_gcomp(m_bias_dag)
#> Estimated Marginal ATE (G-computation): 1.092616 
#> [1] 1.092616
```
