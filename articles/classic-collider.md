# Collider

A collider is a variable caused by two others. Here `C` is caused by
both the exposure `X` and the outcome `Y`. The path `X -> C <- Y` is
closed until `C` is conditioned on, which opens it. Adjusting for a
collider adds bias where there was none.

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

collider_dag <- dagitty('dag {
  X [exposure, pos="0,0"]
  C [pos="1,-1"]
  Y [outcome, pos="2,0"]

  X -> C <- Y
  X -> Y
}')
```

## 2. Draw the DAG

``` r

plot_dag_custom(collider_dag)
```

![](classic-collider_files/figure-html/plot-1.png)

## 3. Find open and closed paths

Without adjustment, the only open path is the causal one. `X -> C <- Y`
is closed at the collider, and the minimal adjustment set is empty.

``` r

dag_paths_table(collider_dag)
```

| Paths X -\> Y                             | Status |
|-------------------------------------------|--------|
| X -\> C \<- Y                             | Closed |
| X -\> Y                                   | Open   |
| Unadjusted (no variables conditioned on). |        |

``` r

dag_paths_table(collider_dag, adjusted = TRUE)
```

| Paths X -\> Y                                       | Status |
|-----------------------------------------------------|--------|
| X -\> C \<- Y                                       | Closed |
| X -\> Y                                             | Open   |
| Adjusted for minimal adjustment set: (none needed). |        |

Adjusting for `C` opens `X -> C <- Y`.

``` r

dag_paths_table(collider_dag, adjustment_set = "C")
```

| Paths X -\> Y    | Status |
|------------------|--------|
| X -\> C \<- Y    | Open   |
| X -\> Y          | Open   |
| Adjusted for: C. |        |

## 4. Simulate data

[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
writes an R script that simulates data in topological order. Each causal
path gets a named coefficient, `b_<parent>_<child>`, and there are two
ways to set them:

- **Default coefficients.** Leave out `coefficients`, and every path
  coefficient is 1. The true effect is then easy to work out by hand:
  the total effect of `X` on `Y` is the number of directed paths from
  `X` to `Y`. This is the quickest way to see how the DAG’s structure,
  not the size of its effects, drives bias.
- **User-supplied coefficients.** Pass a named list to `coefficients`,
  e.g. `coefficients = list(b_X_Y = 0.5, "Y -> C" = 2)`. Each name is
  either a coefficient name from the script (`b_X_Y`) or the path itself
  (`"X -> Y"`). Paths you leave out keep the default of 1, and a name
  that is not a path in the DAG is an error. Use this to match the
  effect sizes of a real study, to make a bias larger or smaller, or to
  check that a method recovers effects other than 1.

### Default coefficients

`Y` has a descendant (`C`), so `C` is simulated from the continuous `Y`.
All path coefficients are 1, so the true effect of `X` on `Y` is 1.

``` r

sim_code <- dag_to_sim_script(collider_dag, n = 2000, seed = 1747,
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
#> b_X_Y <- 1.0
#> b_X_C <- 1.0
#> b_Y_C <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous binary variable: X
#> X <- rbinom(n, size = 1, prob = 0.5)
#> 
#> # Endogenous continuous variable: Y
#> Y <- X * b_X_Y + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: C
#> C <- X * b_X_C + Y * b_Y_C + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   Y = Y,
#>   C = C
#> )
#> 
#> # Preview simulated data
#> head(d)
eval(parse(text = sim_code))
#>   X          Y          C
#> 1 1  1.6913617  3.4330702
#> 2 1  1.9117336  2.0155612
#> 3 1  0.7711789  1.7691458
#> 4 0 -1.0073113 -0.9294325
#> 5 0 -1.6291289 -2.2936535
#> 6 0  0.6286274 -0.0816561
```

### User-supplied coefficients

Here the true effect of `X` on `Y` is 0.5, and `Y` has a stronger effect
on `C` (2). `b_X_C` is not listed, so it stays at 1.

``` r

my_coefficients <- list(b_X_Y = 0.5, "Y -> C" = 2)
custom_code <- dag_to_sim_script(collider_dag, n = 10000, seed = 1747,
                                 binary_nodes = "X", outcome_type = "continuous",
                                 coefficients = my_coefficients)
cat(custom_code)
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(1747)
#> n <- 1e+04
#> 
#> # --- 1. Path Coefficients ---
#> b_X_Y <- 0.5
#> b_X_C <- 1.0
#> b_Y_C <- 2.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous binary variable: X
#> X <- rbinom(n, size = 1, prob = 0.5)
#> 
#> # Endogenous continuous variable: Y
#> Y <- X * b_X_Y + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: C
#> C <- X * b_X_C + Y * b_Y_C + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   Y = Y,
#>   C = C
#> )
#> 
#> # Preview simulated data
#> head(d)
```

The script is run in its own environment, so its data frame does not
replace `d` from the default simulation. It uses a larger sample
(`n = 10000`) so the estimates sit close to the true values.
G-computation recovers the new true effect.

``` r

# True effect: the only causal path is X -> Y
my_coefficients$b_X_Y
#> [1] 0.5

custom_env <- new.env()
eval(parse(text = custom_code), envir = custom_env)
#>   X           Y          C
#> 1 1  0.69873641  4.5423124
#> 2 1  0.05976643  2.0734667
#> 3 1  0.24309204  0.3785363
#> 4 0 -0.32166627 -1.0482312
#> 5 0 -1.90219789 -3.7188022
#> 6 0  0.26934089 -0.9560761
eval(parse(text = emit_gcomputation_script(collider_dag, include_bootstrap = FALSE)),
     envir = custom_env)
#> Estimated Marginal ATE (G-computation): 0.5240189

# Adjusting for the collider C is biased (true value: 0.5)
coef(lm(Y ~ X + C, data = custom_env$d))[["X"]]
#> [1] -0.2907554
```

The rest of this vignette uses `d`, the data simulated with the default
coefficients.

## 5. Frequentist estimation

### G-computation

[`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md)
fits an outcome model on the minimal adjustment set, predicts each
person’s outcome with `X` set to 1 and to 0, and averages the
difference. It adds a bootstrapped confidence interval.

``` r

gcomp_code <- emit_gcomputation_script(collider_dag, n_bootstrap = 200)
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
#> Estimated Marginal ATE (G-computation): 0.9958055 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 0.9050,  1.0776 )  
#> Calculations and Intervals on Original Scale
```

### Inverse probability weighting

[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
weights each person by the inverse probability of the exposure they
received, given the confounders. There are none here, so the weights are
all 1 and the estimate is the difference in means.

``` r

eval(parse(text = emit_ipw_script(collider_dag, n_bootstrap = 200)))
#> Estimated average treatment effect (IPW): 0.9958055 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 0.9012,  1.0855 )  
#> Calculations and Intervals on Original Scale
```

### Adjusting for the collider

With these coefficients, `E[Y | X, C]` depends on `C` but not on `X`, so
adjusting for `C` moves the estimate from the true effect (1) to about
0.

``` r

fits <- list("Y ~ X" = lm(Y ~ X, data = d), "Y ~ X + C" = lm(Y ~ X + C, data = d))
t(sapply(fits, function(f) c(estimate = coef(f)[["X"]], confint(f)["X", ])))
#>              estimate      2.5 %     97.5 %
#> Y ~ X      0.99580551  0.9096410 1.08197007
#> Y ~ X + C -0.03764897 -0.1133228 0.03802484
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

bfit_correct  <- fit_brm(Y ~ X, d, "collider-correct")
bfit_collider <- fit_brm(Y ~ X + C, d, "collider-collider")
brms::fixef(bfit_correct)
#>               Estimate  Est.Error        Q2.5     Q97.5
#> Intercept -0.005319811 0.03080857 -0.06771225 0.0539121
#> X          0.995546929 0.04391409  0.90950693 1.0840548
brms::fixef(bfit_collider)
#>              Estimate  Est.Error        Q2.5     Q97.5
#> Intercept  0.02383208 0.02230806 -0.01984701 0.0675004
#> X         -0.03812580 0.03953551 -0.11759785 0.0369586
#> C          0.48796802 0.01132591  0.46701251 0.5104704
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
  data.frame(model = "Y ~ X", ate = posterior_ate(bfit_correct, d)),
  data.frame(model = "Y ~ X + C (collider)", ate = posterior_ate(bfit_collider, d))
)
aggregate(ate ~ model, data = ate_draws,
          FUN = function(x) round(quantile(x, c(0.025, 0.5, 0.975)), 2))
#>                  model ate.2.5% ate.50% ate.97.5%
#> 1                Y ~ X     0.91    1.00      1.08
#> 2 Y ~ X + C (collider)    -0.12   -0.04      0.04
```

``` r

ggplot(ate_draws, aes(x = ate, fill = model)) +
  geom_density(alpha = 0.6, colour = NA) +
  geom_vline(xintercept = 1, linetype = "dashed") +
  labs(x = "Posterior effect of X on Y", y = "Density", fill = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom")
```

![](classic-collider_files/figure-html/brms-plot-1.png)

More data or a stronger prior does not fix this. The posterior for the
model with `C` is precise, and it is centered on the wrong value.

## Summary

- A collider blocks the path through it until it is conditioned on.
- The minimal adjustment set is empty, and adjusting for `C` opens
  `X -> C <- Y`, biasing the estimate.
- G-computation, IPW and Bayesian G-computation all recover the true
  effect of 1 when `C` is left out.
