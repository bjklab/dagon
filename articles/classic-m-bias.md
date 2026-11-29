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

sim_code <- dag_to_sim_script(m_bias_dag, n = 2000, seed = 1747,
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
#>           U2         U1 X          Y          M
#> 1  1.1822688  0.3619147 1  2.3810052  3.1873087
#> 2  0.1548002  0.7296019 1  0.7145666  2.4963036
#> 3 -0.2868550 -0.8932204 1  0.4562370 -1.9176968
#> 4  1.3387479 -0.4663158 1  2.0170816  2.2987935
#> 5 -1.0995845 -0.5332239 0 -3.0017824 -1.7689920
#> 6  0.9202157 -0.6217943 0  1.1895566  0.7329242
```

### User-supplied coefficients

Here the true effect of `X` on `Y` is 0.5, and the four paths through
the latent variables are stronger (2). Stronger paths into and out of
`M` make the bias from adjusting for `M` larger.

``` r

my_coefficients <- list(b_X_Y = 0.5, "U1 -> X" = 2, "U1 -> M" = 2, "U2 -> M" = 2, "U2 -> Y" = 2)
custom_code <- dag_to_sim_script(m_bias_dag, n = 10000, seed = 1747,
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
#>           U2         U1 X           Y          M
#> 1  1.1822688 -0.6009162 1  1.68947131 -0.2487934
#> 2  0.1548002 -0.1672256 1  1.96583160 -0.2452445
#> 3 -0.2868550  0.8233741 1  0.04099814  1.0968577
#> 4  1.3387479  0.1867521 1  2.93805264  3.3355707
#> 5 -1.0995845 -0.1001499 1 -2.08374222 -1.8413688
#> 6  0.9202157 -0.7875182 0  0.87377105 -0.2217846
eval(parse(text = emit_gcomputation_script(m_bias_dag, include_bootstrap = FALSE)),
     envir = custom_env)
#> Estimated Marginal ATE (G-computation): 0.4577495

# Adjusting for M is biased (true value: 0.5)
coef(lm(Y ~ X + M, data = custom_env$d))[["X"]]
#> [1] -0.8075077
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
#> Estimated Marginal ATE (G-computation): 1.008472 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 0.876,  1.132 )  
#> Calculations and Intervals on Original Scale
```

### Inverse probability weighting

[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md)
weights each person by the inverse probability of the exposure they
received, given the confounders. There are none here, so the weights are
all 1 and the estimate is the difference in means.

``` r

eval(parse(text = emit_ipw_script(m_bias_dag, n_bootstrap = 200)))
#> Estimated average treatment effect (IPW): 1.008472 
#> BOOTSTRAP CONFIDENCE INTERVAL CALCULATIONS
#> Based on 200 bootstrap replicates
#> 
#> CALL : 
#> boot.ci(boot.out = boot_res, type = "norm")
#> 
#> Intervals : 
#> Level      Normal        
#> 95%   ( 0.861,  1.141 )  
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
#> Y ~ X          1.008472 0.8818961 1.1350471
#> Y ~ X + M      0.729552 0.6111507 0.8479534
#> Y ~ X + M + U2 1.038302 0.9448115 1.1317919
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

bfit_correct <- fit_brm(Y ~ X, d, "m-bias-correct")
bfit_m       <- fit_brm(Y ~ X + M, d, "m-bias-m")
brms::fixef(bfit_correct)
#>             Estimate  Est.Error       Q2.5      Q97.5
#> Intercept -0.0222873 0.04974807 -0.1190826 0.07552916
#> X          1.0083161 0.06251852  0.8843020 1.13232093
brms::fixef(bfit_m)
#>            Estimate  Est.Error       Q2.5     Q97.5
#> Intercept 0.1370403 0.04597954 0.04364116 0.2271173
#> X         0.7287270 0.05860693 0.61598527 0.8460371
#> M         0.3439504 0.01702121 0.31003200 0.3759679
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
#> 1     Y ~ X     0.88    1.01      1.13
#> 2 Y ~ X + M     0.62    0.73      0.85
```

``` r

ggplot(ate_draws, aes(x = ate, fill = model)) +
  geom_density(alpha = 0.6, colour = NA) +
  geom_vline(xintercept = 1, linetype = "dashed") +
  labs(x = "Posterior effect of X on Y", y = "Density", fill = NULL) +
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
