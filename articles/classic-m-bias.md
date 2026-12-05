# M-bias

In M-bias, a variable `M` is a collider between an unobserved cause of
the exposure (`U1`) and an unobserved cause of the outcome (`U2`). `M`
is associated with both `X` and `Y`, so it can look like a confounder.
It is not one: the path `X <- U1 -> M <- U2 -> Y` is closed at `M` until
`M` is adjusted for.

This vignette starts from the DAG and works through each *dagon*
function: drawing the DAG, listing its paths, simulating data, and
estimating the effect with frequentist and Bayesian (*brms*) models.

``` r

library(dagon)
library(dagitty)
library(ggplot2)
```

## 1. Specify the DAG

`U1` and `U2` are declared `[latent]`: they are not measured.

Each node’s `pos="x,y"` attribute sets where
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
draws it: the exposure `X` on the left, the outcome `Y` on the right,
and the other variables in between (a larger `y` is drawn higher).

``` r

m_bias_dag <- dagitty('dag {
  X [exposure, pos="0,0"]
  U1 [latent, pos="0.5,2"]
  M [pos="1,1"]
  U2 [latent, pos="1.5,2"]
  Y [outcome, pos="2,0"]

  U1 -> X
  U1 -> M
  U2 -> M
  U2 -> Y
  X -> Y
}')
```

## 2. Draw the DAG

The latent variables are drawn as circled letters.

``` r

plot_dag_custom(m_bias_dag)
```

![](classic-m-bias_files/figure-html/plot-1.png)

## 3. Find open and closed paths

The minimal adjustment set is empty: the only backdoor path is already
closed at `M`.

``` r

dag_paths_table(m_bias_dag)
```

| Paths X -\> Y                             | Status |
|-------------------------------------------|--------|
| X -\> Y                                   | Open   |
| X \<- U1 -\> M \<- U2 -\> Y               | Closed |
| Unadjusted (no variables conditioned on). |        |

``` r

dag_paths_table(m_bias_dag, adjusted = TRUE)
```

| Paths X -\> Y                                       | Status |
|-----------------------------------------------------|--------|
| X -\> Y                                             | Open   |
| X \<- U1 -\> M \<- U2 -\> Y                         | Closed |
| Adjusted for minimal adjustment set: (none needed). |        |

Adjusting for `M` opens the M-bias path.

``` r

dag_paths_table(m_bias_dag, adjustment_set = "M")
```

| Paths X -\> Y               | Status |
|-----------------------------|--------|
| X -\> Y                     | Open   |
| X \<- U1 -\> M \<- U2 -\> Y | Open   |
| Adjusted for: M.            |        |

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
  e.g. `coefficients = list(b_X_Y = 0.5, "U1 -> M" = 2)`. Each name is
  either a coefficient name from the script (`b_X_Y`) or the path itself
  (`"X -> Y"`). Paths you leave out keep the default of 1, and a name
  that is not a path in the DAG is an error. Use this to match the
  effect sizes of a real study, to make a bias larger or smaller, or to
  check that a method recovers effects other than 1.

### Default coefficients

The simulation includes the latent variables, so `d` has columns `U1`
and `U2`. The models below leave them out, as if they were not measured.
The binary `X` is simulated with
[`plogis()`](https://rdrr.io/r/stats/Logistic.html). All path
coefficients are 1, so the true effect of `X` on `Y` is 1.

``` r

sim_code <- dag_to_sim_script(m_bias_dag, n = 2000, seed = 16,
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
#> b_U1_X <- 1.0
#> b_U2_Y <- 1.0
#> b_X_Y <- 1.0
#> b_U1_M <- 1.0
#> b_U2_M <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: U2
#> U2 <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Exogenous continuous variable: U1
#> U1 <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous binary variable: X (using plogis)
#> X <- rbinom(n, size = 1, prob = plogis(0.5 + U1 * b_U1_X))
#> 
#> # Endogenous continuous variable: Y
#> Y <- U2 * b_U2_Y + X * b_X_Y + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: M
#> M <- U1 * b_U1_M + U2 * b_U2_M + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   U2 = U2,
#>   U1 = U1,
#>   X = X,
#>   Y = Y,
#>   M = M
#> )
#> 
#> # Preview simulated data
#> head(d)
eval(parse(text = sim_code))
#>           U2          U1 X          Y          M
#> 1  0.4764134 -0.67810704 1  1.0811665 -0.7878036
#> 2 -0.1253800  0.32437415 0 -0.4819645 -1.9247335
#> 3  1.0962162 -0.78494195 0 -0.2391801 -0.1174340
#> 4 -1.4442290 -0.82232630 1 -0.7203975 -1.5291992
#> 5  1.1478293 -0.09171464 1  1.2965449  0.1708869
#> 6 -0.4684120  0.70281086 1  0.5830721  0.3006271
```

### User-supplied coefficients

Here the true effect of `X` on `Y` is 0.5, and the four paths through
the latent variables are stronger (2). Stronger paths into and out of
`M` make the bias from adjusting for `M` larger.

``` r

my_coefficients <- list(b_X_Y = 0.5, "U1 -> X" = 2, "U1 -> M" = 2, "U2 -> M" = 2, "U2 -> Y" = 2)
custom_code <- dag_to_sim_script(m_bias_dag, n = 10000, seed = 16,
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
#> b_U1_X <- 2.0
#> b_U2_Y <- 2.0
#> b_X_Y <- 0.5
#> b_U1_M <- 2.0
#> b_U2_M <- 2.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: U2
#> U2 <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Exogenous continuous variable: U1
#> U1 <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous binary variable: X (using plogis)
#> X <- rbinom(n, size = 1, prob = plogis(0.5 + U1 * b_U1_X))
#> 
#> # Endogenous continuous variable: Y
#> Y <- U2 * b_U2_Y + X * b_X_Y + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: M
#> M <- U1 * b_U1_M + U2 * b_U2_M + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   U2 = U2,
#>   U1 = U1,
#>   X = X,
#>   Y = Y,
#>   M = M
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
#>           U2         U1 X          Y          M
#> 1  0.4764134  0.7462065 1  0.8825027  2.3264588
#> 2 -0.1253800  0.6274939 1  1.1184009  0.9239084
#> 3  1.0962162 -0.1502463 1  2.1640073  0.9998732
#> 4 -1.4442290  0.4998094 1 -1.9118802 -1.1495825
#> 5  1.1478293  0.7231775 0  2.5246407  3.5456592
#> 6 -0.4684120 -1.3984945 0 -1.4117149 -3.9952357
eval(parse(text = emit_gcomputation_script(m_bias_dag, include_bootstrap = FALSE)),
     envir = custom_env)
#> Estimated Marginal ATE (G-computation): 0.4819178

# Adjusting for M is biased (true value: 0.5)
coef(lm(Y ~ X + M, data = custom_env$d))[["X"]]
#> [1] -0.803937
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

gcomp_code <- emit_gcomputation_script(m_bias_dag, n_bootstrap = 200)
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
#> Estimated Marginal ATE (G-computation): 1.092616 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 0.952,  1.238 )  
#> Calculations and Intervals on Original Scale
```

### Inverse probability weighting

[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
weights each person by the inverse probability of the exposure they
received, given the confounders. There are none here, so the weights are
all 1 and the estimate is the difference in means.

``` r

eval(parse(text = emit_ipw_script(m_bias_dag, n_bootstrap = 200)))
#> Estimated average treatment effect (IPW): 1.092616 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 0.960,  1.223 )  
#> Calculations and Intervals on Original Scale
```

### Adjusting for M

Adjusting for `M` moves the estimate away from the true effect. If the
latent variables could be measured, adjusting for `U1` or `U2` as well
as `M` would close the path again.

``` r

fits <- list(
  "Y ~ X"          = lm(Y ~ X, data = d),
  "Y ~ X + M"      = lm(Y ~ X + M, data = d),
  "Y ~ X + M + U2" = lm(Y ~ X + M + U2, data = d)
)
t(sapply(fits, function(f) c(estimate = coef(f)[["X"]], confint(f)["X", ])))
#>                estimate     2.5 %    97.5 %
#> Y ~ X          1.092616 0.9676220 1.2176095
#> Y ~ X + M      0.794421 0.6787107 0.9101314
#> Y ~ X + M + U2 1.087031 0.9952413 1.1788210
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
            chains = 2, cores = 2, iter = 2000, seed = 16,
            refresh = 0, silent = 2,
            # Save the fit to brms-fits/<name>.rds and reload it on later
            # builds; refit only if the data, formula, prior or Stan code change
            file = file.path("brms-fits", name), file_refit = "on_change")
}
```

``` r

bfit_correct <- fit_brm(Y ~ X, d, "m-bias-correct")
bfit_m       <- fit_brm(Y ~ X + M, d, "m-bias-m")
brms::fixef(bfit_correct)
#>              Estimate  Est.Error       Q2.5      Q97.5
#> Intercept -0.05699349 0.04851284 -0.1518638 0.03339255
#> X          1.08925106 0.06348464  0.9704682 1.21731977
brms::fixef(bfit_m)
#>            Estimate  Est.Error      Q2.5     Q97.5
#> Intercept 0.1235534 0.04488403 0.0357008 0.2116942
#> X         0.7921105 0.05955830 0.6767643 0.9076792
#> M         0.3724300 0.01738707 0.3394115 0.4069677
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
  data.frame(model = "Y ~ X + M", ate = posterior_ate(bfit_m, d))
)
aggregate(ate ~ model, data = ate_draws,
          FUN = function(x) round(quantile(x, c(0.025, 0.5, 0.975)), 2))
#>       model ate.2.5% ate.50% ate.97.5%
#> 1     Y ~ X     0.97    1.09      1.22
#> 2 Y ~ X + M     0.68    0.79      0.91
```

``` r

ggplot(ate_draws, aes(x = ate, colour = model)) +
  geom_density(linewidth = 1, key_glyph = "path", outline.type = "upper", trim = TRUE) +
  geom_vline(xintercept = 1, linetype = "dashed") +
  labs(x = "Posterior effect of X on Y", y = "Density", colour = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom")
```

![](classic-m-bias_files/figure-html/brms-plot-1.png)

## Summary

- `M` is associated with both `X` and `Y`, but it is a collider, not a
  confounder.
- The minimal adjustment set is empty, and adjusting for `M` opens
  `X <- U1 -> M <- U2 -> Y`.
- G-computation, IPW and Bayesian G-computation all recover the true
  effect of 1 when `M` is left out.
