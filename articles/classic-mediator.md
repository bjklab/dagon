# Single mediator

A mediator lies on a causal path from the exposure to the outcome. Here
`X` affects `Y` directly and through `M`. The total effect of `X` on `Y`
needs no adjustment. Adjusting for `M` closes the indirect path and
leaves only the direct effect, so it answers a different question.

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

mediator_dag <- dagitty('dag {
  X [exposure, pos="0,0"]
  M [pos="1,1"]
  Y [outcome, pos="2,0"]

  X -> M -> Y
  X -> Y
}')
```

## 2. Draw the DAG

All variables are observed, so all are drawn as plain letters.

``` r

plot_dag_custom(mediator_dag)
```

![](classic-mediator_files/figure-html/plot-1.png)

## 3. Find open and closed paths

Without adjustment, both causal paths from `X` to `Y` are open. There
are no backdoor paths, so the minimal adjustment set is empty.

``` r

dag_paths_table(mediator_dag)
```

| Paths X → Y                               | Status |
|-------------------------------------------|--------|
| X → M → Y                                 | Open   |
| X → Y                                     | Open   |
| Unadjusted (no variables conditioned on). |        |

``` r

dag_paths_table(mediator_dag, adjusted = TRUE)
```

| Paths X → Y                                         | Status |
|-----------------------------------------------------|--------|
| X → M → Y                                           | Open   |
| X → Y                                               | Open   |
| Adjusted for minimal adjustment set: (none needed). |        |

Adjusting for `M` closes the indirect path `X -> M -> Y`.

``` r

dag_paths_table(mediator_dag, adjustment_set = "M")
```

| Paths X → Y      | Status |
|------------------|--------|
| X → M → Y        | Closed |
| X → Y            | Open   |
| Adjusted for: M. |        |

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
  e.g. `coefficients = list(b_X_Y = 0.5, "X -> M" = 2)`. Each name is
  either a coefficient name from the script (`b_X_Y`) or the path itself
  (`"X -> Y"`). Paths you leave out keep the default of 1, and a name
  that is not a path in the DAG is an error. Use this to match the
  effect sizes of a real study, to make a bias larger or smaller, or to
  check that a method recovers effects other than 1.

### Default coefficients

Every path coefficient is 1, so the true total effect of `X` on `Y` is 2
(1 directly plus 1 × 1 through `M`), and the true direct effect is 1.

``` r

sim_code <- dag_to_sim_script(mediator_dag, n = 2000, seed = 16,
                              binary_nodes = "X", outcome_type = "continuous")
cat(sim_code)
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 2000
#> 
#> # --- 1. Path Coefficients ---
#> b_X_M <- 1.0
#> b_M_Y <- 1.0
#> b_X_Y <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous binary variable: X
#> X <- rbinom(n, size = 1, prob = 0.5)
#> 
#> # Endogenous continuous variable: M
#> M <- X * b_X_M + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: Y
#> Y <- M * b_M_Y + X * b_X_Y + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   M = M,
#>   Y = Y
#> )
#> 
#> # Preview simulated data
#> head(d)
eval(parse(text = sim_code))
#>   X          M          Y
#> 1 1  0.3278837 -0.2016716
#> 2 0 -0.5313327  0.7343918
#> 3 0 -1.7151018 -1.1365075
#> 4 0 -1.2463961 -2.1163649
#> 5 1  1.4838121  2.9606081
#> 6 0  0.4485247 -1.6070558
```

### User-supplied coefficients

Here the path from `X` to `M` is weaker (0.5), the path from `M` to `Y`
is stronger (2), and the direct effect is 0.5. The true total effect is
0.5 + 0.5 × 2 = 1.5, and the true direct effect is 0.5.

``` r

my_coefficients <- list(b_X_M = 0.5, b_M_Y = 2, b_X_Y = 0.5)
custom_code <- dag_to_sim_script(mediator_dag, n = 10000, seed = 16,
                                 binary_nodes = "X", outcome_type = "continuous",
                                 coefficients = my_coefficients)
cat(custom_code)
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1e+04
#> 
#> # --- 1. Path Coefficients ---
#> b_X_M <- 0.5
#> b_M_Y <- 2.0
#> b_X_Y <- 0.5
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous binary variable: X
#> X <- rbinom(n, size = 1, prob = 0.5)
#> 
#> # Endogenous continuous variable: M
#> M <- X * b_X_M + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: Y
#> Y <- M * b_M_Y + X * b_X_Y + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   M = M,
#>   Y = Y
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

# True total effect: direct path plus the path through M
with(my_coefficients, b_X_Y + b_X_M * b_M_Y)
#> [1] 1.5

custom_env <- new.env()
eval(parse(text = custom_code), envir = custom_env)
#>   X           M          Y
#> 1 1  0.10475312  1.1802974
#> 2 0 -0.35658453  0.6713842
#> 3 0 -1.33539626 -1.7337395
#> 4 0 -0.27616848 -0.4524541
#> 5 1 -0.35128444  0.3098845
#> 6 0  0.05148415 -1.2400437
eval(parse(text = emit_gcomputation_script(mediator_dag, include_bootstrap = FALSE)),
     envir = custom_env)
#> Estimated Marginal ATE (G-computation): 1.531489

# Adjusting for M gives the direct effect (true value: 0.5)
coef(lm(Y ~ X + M, data = custom_env$d))[["X"]]
#> [1] 0.515342
```

The rest of this vignette uses `d`, the data simulated with the default
coefficients.

## 5. Frequentist estimation

### G-computation

[`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md)
fits an outcome model on the minimal adjustment set (here, none),
predicts each person’s outcome with `X` set to 1 and to 0, and averages
the difference. It adds a bootstrapped confidence interval.

``` r

gcomp_code <- emit_gcomputation_script(mediator_dag, n_bootstrap = 200)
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
#> Estimated Marginal ATE (G-computation): 2.0708 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 1.957,  2.193 )  
#> Calculations and Intervals on Original Scale
```

### Inverse probability weighting

[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
weights each person by the inverse probability of the exposure they
received, given the confounders. There are none here, so the weights are
all 1 and the estimate is the difference in means.

``` r

eval(parse(text = emit_ipw_script(mediator_dag, n_bootstrap = 200)))
#> Estimated average treatment effect (IPW): 2.0708 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 1.955,  2.198 )  
#> Calculations and Intervals on Original Scale
```

### Adjusting for the mediator

Adding `M` to the regression gives the direct effect (about 1), not the
total effect (about 2).

``` r

fit_total  <- lm(Y ~ X, data = d)
fit_direct <- lm(Y ~ X + M, data = d)
rbind(total = confint(fit_total)["X", ], direct = confint(fit_direct)["X", ])
#>            2.5 %   97.5 %
#> total  1.9458331 2.195766
#> direct 0.9599999 1.159395
```

## 6. Bayesian estimation with brms

The same two models are fitted with *brms*, using a weakly informative
`normal(0, 2)` prior on the regression coefficients. Each fit is saved
in `vignettes/brms-fits/` and reloaded when the vignette is rebuilt, so
Stan only runs again if the data, formula, prior or Stan code change.

``` r

fit_brm <- function(formula, data, name) {
  dir.create("brms-fits", showWarnings = FALSE)
  brms::brm(formula, data = data,
            prior = brms::prior(normal(0, 2), class = "b"),
            chains = 2, cores = 2, iter = 2000, seed = 16,
            refresh = 0, silent = 2,
            # Save the fit to brms-fits/<name>.rds and reload it on later
            # builds; refit only if the data, formula, prior or Stan code change
            file = file.path("brms-fits", name), file_refit = "on_change")
}
```

``` r

bfit_total  <- fit_brm(Y ~ X, d, "mediator-total")
bfit_direct <- fit_brm(Y ~ X + M, d, "mediator-direct")
brms::fixef(bfit_total)
#>              Estimate  Est.Error       Q2.5      Q97.5
#> Intercept -0.06543279 0.04580210 -0.1522718 0.02693676
#> X          2.06812337 0.06303849  1.9389549 2.18771905
brms::fixef(bfit_direct)
#>              Estimate  Est.Error       Q2.5     Q97.5
#> Intercept -0.04985953 0.03331977 -0.1148970 0.0170038
#> X          1.05969000 0.05092916  0.9645723 1.1626219
#> M          0.98537460 0.02250546  0.9408173 1.0274310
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
  data.frame(model = "Y ~ X (total effect)", ate = posterior_ate(bfit_total, d)),
  data.frame(model = "Y ~ X + M (direct effect)", ate = posterior_ate(bfit_direct, d))
)
aggregate(ate ~ model, data = ate_draws,
          FUN = function(x) round(quantile(x, c(0.025, 0.5, 0.975)), 2))
#>                       model ate.2.5% ate.50% ate.97.5%
#> 1      Y ~ X (total effect)     1.94    2.07      2.19
#> 2 Y ~ X + M (direct effect)     0.96    1.06      1.16
```

``` r

ggplot(ate_draws, aes(x = ate, colour = model)) +
  geom_density(linewidth = 1, key_glyph = "path", outline.type = "upper", trim = TRUE) +
  geom_vline(xintercept = c(1, 2), linetype = "dashed") +
  labs(x = "Posterior effect of X on Y", y = "Density", colour = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom")
```

![](classic-mediator_files/figure-html/brms-plot-1.png)

The posterior for the model without `M` is centered on the total effect
(2). The posterior for the model with `M` is centered on the direct
effect (1).

## Summary

- The minimal adjustment set for the total effect of `X` on `Y` is
  empty.
- Adjusting for a mediator closes the indirect path. The estimate is
  then the direct effect, which is not the total effect.
- G-computation, IPW and Bayesian G-computation all recover the total
  effect when the adjustment set comes from the DAG.
