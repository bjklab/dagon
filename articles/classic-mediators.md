# Multiple mediators

With several mediators, `X` affects `Y` through each of them and, here,
also directly. The total effect is the sum of the effects along every
causal path. It needs no adjustment. Adjusting for some or all of the
mediators removes their paths from the estimate.

This vignette starts from the DAG and works through each *dagon*
function: drawing the DAG, listing its paths, simulating data, and
estimating the effect with frequentist and Bayesian (*brms*) models.

``` r

library(dagon)
library(dagitty)
library(ggplot2)
```

## 1. Specify the DAG

Each node’s `pos="x,y"` attribute sets where
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
draws it: the exposure `X` on the left, the outcome `Y` on the right,
and the other variables in between (a larger `y` is drawn higher).

``` r

mediators_dag <- dagitty('dag {
  X [exposure, pos="0,0"]
  M1 [pos="1,1"]
  M2 [pos="1,-1"]
  Y [outcome, pos="2,0"]

  X -> M1 -> Y
  X -> M2 -> Y
  X -> Y
}')
```

## 2. Draw the DAG

``` r

plot_dag_custom(mediators_dag)
```

![](classic-mediators_files/figure-html/plot-1.png)

## 3. Find open and closed paths

All three causal paths are open without adjustment, and the minimal
adjustment set is empty.

``` r

dag_paths_table(mediators_dag)
```

| Paths X -\> Y                             | Status |
|-------------------------------------------|--------|
| X -\> M1 -\> Y                            | Open   |
| X -\> M2 -\> Y                            | Open   |
| X -\> Y                                   | Open   |
| Unadjusted (no variables conditioned on). |        |

``` r

dag_paths_table(mediators_dag, adjusted = TRUE)
```

| Paths X -\> Y                                       | Status |
|-----------------------------------------------------|--------|
| X -\> M1 -\> Y                                      | Open   |
| X -\> M2 -\> Y                                      | Open   |
| X -\> Y                                             | Open   |
| Adjusted for minimal adjustment set: (none needed). |        |

Each mediator closes its own path. Adjusting for `M1` alone leaves two
causal paths open. Adjusting for both leaves only `X -> Y`.

``` r

dag_paths_table(mediators_dag, adjustment_set = "M1")
```

| Paths X -\> Y     | Status |
|-------------------|--------|
| X -\> M1 -\> Y    | Closed |
| X -\> M2 -\> Y    | Open   |
| X -\> Y           | Open   |
| Adjusted for: M1. |        |

``` r

dag_paths_table(mediators_dag, adjustment_set = c("M1", "M2"))
```

| Paths X -\> Y         | Status |
|-----------------------|--------|
| X -\> M1 -\> Y        | Closed |
| X -\> M2 -\> Y        | Closed |
| X -\> Y               | Open   |
| Adjusted for: M1, M2. |        |

## 4. Simulate data

Each path gets its own named coefficient in the simulation script
(`b_X_M1`, `b_M1_Y`, …). All are 1, so the true total effect of `X` on
`Y` is 3.

``` r

sim_code <- dag_to_sim_script(mediators_dag, n = 2000, seed = 1747,
                              binary_nodes = "X", outcome_type = "continuous")
cat(sim_code)
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(1747)
#> n <- 2000
#> 
#> # --- 1. Path Coefficients ---
#> b_X_M2 <- 1.0
#> b_X_M1 <- 1.0
#> b_M1_Y <- 1.0
#> b_M2_Y <- 1.0
#> b_X_Y <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous binary variable: X
#> X <- rbinom(n, size = 1, prob = 0.5)
#> 
#> # Endogenous continuous variable: M2
#> M2 <- X * b_X_M2 + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: M1
#> M1 <- X * b_X_M1 + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: Y
#> Y <- M1 * b_M1_Y + M2 * b_M2_Y + X * b_X_Y + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   M2 = M2,
#>   M1 = M1,
#>   Y = Y
#> )
#> 
#> # Preview simulated data
#> head(d)
eval(parse(text = sim_code))
#>   X         M2          M1          Y
#> 1 1  1.6913617  1.74170846  4.6318066
#> 2 1  1.9117336  0.10382769  2.5753277
#> 3 1  0.7711789  0.99796688  2.5122378
#> 4 0 -1.0073113  0.07787879 -1.2510987
#> 5 0 -1.6291289 -0.66452457 -4.1958513
#> 6 0  0.6286274 -0.71028349  0.1876848
```

## 5. Frequentist estimation

### G-computation

[`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md)
fits an outcome model on the minimal adjustment set, predicts each
person’s outcome with `X` set to 1 and to 0, and averages the
difference. It adds a bootstrapped confidence interval.

``` r

gcomp_code <- emit_gcomputation_script(mediators_dag, n_bootstrap = 200)
cat(gcomp_code)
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
#> 
#> # --- 2. Bootstrapped Confidence Interval (Section 3.2.1) ---
#> library(boot)
#> n_bootstrap <- 200
#> 
#> bootstrap_gcomp <- function(data, indices) {
#>   d_boot <- data[indices, ]
#>   model <- lm(Y ~ X, data = d_boot)
#>   d_boot$EX1 <- predict(model, newdata = transform(d_boot, X = 1))
#>   d_boot$EX0 <- predict(model, newdata = transform(d_boot, X = 0))
#>   return(with(d_boot, mean(EX1) - mean(EX0)))
#> }
#> 
#> boot_res <- boot(data = d, statistic = bootstrap_gcomp, R = n_bootstrap)
#> boot_ci_res <- boot.ci(boot_res, type = 'norm')
#> print(boot_ci_res)
eval(parse(text = gcomp_code))
#> Estimated Marginal ATE (G-computation): 3.059531 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 2.904,  3.212 )  
#> Calculations and Intervals on Original Scale
```

### Inverse probability weighting

[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
weights each person by the inverse probability of the exposure they
received, given the confounders. There are none here, so the weights are
all 1 and the estimate is the difference in means.

``` r

eval(parse(text = emit_ipw_script(mediators_dag, n_bootstrap = 200)))
#> Estimated average treatment effect (IPW): 3.059531 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 2.901,  3.220 )  
#> Calculations and Intervals on Original Scale
```

### Adjusting for the mediators

Each mediator added to the regression removes its path from the
estimate.

``` r

fits <- list(
  "Y ~ X"           = lm(Y ~ X, data = d),
  "Y ~ X + M1"      = lm(Y ~ X + M1, data = d),
  "Y ~ X + M1 + M2" = lm(Y ~ X + M1 + M2, data = d)
)
t(sapply(fits, function(f) c(estimate = coef(f)[["X"]], confint(f)["X", ])))
#>                  estimate     2.5 %   97.5 %
#> Y ~ X           3.0595314 2.9045895 3.214473
#> Y ~ X + M1      1.8698068 1.7284729 2.011141
#> Y ~ X + M1 + M2 0.8920395 0.7834467 1.000632
```

## 6. Bayesian estimation with brms

The same models are fitted with *brms*, using a weakly informative
`normal(0, 2)` prior on the regression coefficients. Each fit is saved
in `vignettes/brms-fits/` and reloaded when the vignette is rebuilt, so
Stan only runs again if the data, formula, prior or Stan code change.

``` r

fit_brm <- function(formula, data, name) {
  dir.create("brms-fits", showWarnings = FALSE)
  brms::brm(formula, data = data,
            prior = brms::prior(normal(0, 2), class = "b"),
            chains = 2, cores = 2, iter = 2000, seed = 1747,
            refresh = 0, silent = 2,
            # Save the fit to brms-fits/<name>.rds and reload it on later
            # builds; refit only if the data, formula, prior or Stan code change
            file = file.path("brms-fits", name), file_refit = "on_change")
}
```

``` r

bfit_total <- fit_brm(Y ~ X, d, "mediators-total")
bfit_m1    <- fit_brm(Y ~ X + M1, d, "mediators-m1")
bfit_both  <- fit_brm(Y ~ X + M1 + M2, d, "mediators-both")
brms::fixef(bfit_total)
#>              Estimate  Est.Error       Q2.5      Q97.5
#> Intercept -0.03804454 0.05678962 -0.1489545 0.07375315
#> X          3.05274767 0.07884035  2.9016160 3.20564276
brms::fixef(bfit_both)
#>             Estimate  Est.Error        Q2.5      Q97.5
#> Intercept 0.01918996 0.03178440 -0.04359989 0.08352582
#> X         0.89012934 0.05558679  0.77608863 0.99308241
#> M1        1.03150323 0.02218842  0.98816518 1.07275220
#> M2        1.01685860 0.02280100  0.97323926 1.06052303
```

Bayesian G-computation does the same steps as the frequentist version,
once for each posterior draw: it predicts every outcome with `X` set to
1 and to 0 and averages the difference. This gives a posterior
distribution of the average treatment effect.

``` r

posterior_ate <- function(fit, data) {
  ey1 <- brms::posterior_epred(fit, newdata = transform(data, X = 1))
  ey0 <- brms::posterior_epred(fit, newdata = transform(data, X = 0))
  rowMeans(ey1 - ey0)
}

ate_draws <- rbind(
  data.frame(model = "Y ~ X", ate = posterior_ate(bfit_total, d)),
  data.frame(model = "Y ~ X + M1", ate = posterior_ate(bfit_m1, d)),
  data.frame(model = "Y ~ X + M1 + M2", ate = posterior_ate(bfit_both, d))
)
aggregate(ate ~ model, data = ate_draws,
          FUN = function(x) round(quantile(x, c(0.025, 0.5, 0.975)), 2))
#>             model ate.2.5% ate.50% ate.97.5%
#> 1           Y ~ X     2.90    3.05      3.21
#> 2      Y ~ X + M1     1.72    1.86      2.01
#> 3 Y ~ X + M1 + M2     0.78    0.89      0.99
```

``` r

ggplot(ate_draws, aes(x = ate, fill = model)) +
  geom_density(alpha = 0.6, colour = NA) +
  geom_vline(xintercept = c(1, 2, 3), linetype = "dashed") +
  labs(x = "Posterior effect of X on Y", y = "Density", fill = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom")
```

![](classic-mediators_files/figure-html/brms-plot-1.png)

The posteriors are centered near 3, 2 and 1: each mediator in the model
takes one causal path out of the estimate.

## Summary

- The total effect of `X` on `Y` is the sum over all causal paths, and
  the minimal adjustment set for it is empty.
- Each mediator in the adjustment set closes one causal path, so the
  estimate shrinks towards the direct effect.
- G-computation, IPW and Bayesian G-computation all recover the total
  effect of 3 when the adjustment set comes from the DAG.
