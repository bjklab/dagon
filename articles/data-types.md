# One DAG, different data types

A DAG says which variables affect which. It does not say whether those
variables are continuous, binary or counts. The adjustment set depends
only on the DAG, so it is the same for every data type. The size of the
effect, the scale it is measured on, and how well a model recovers it
are not.

This vignette simulates one DAG with a continuous, a binary and a count
(Poisson) outcome, using the same path coefficients each time, and looks
at what changes.

``` r

library(dagon)
library(dagitty)
library(ggplot2)
```

## 1. The DAG

`Z` confounds the effect of `X` on `Y`.

``` r

dag <- dagitty('dag {
  X [exposure, pos="0,0"]
  Z [pos="1,1"]
  Y [outcome, pos="2,0"]

  Z -> X
  Z -> Y
  X -> Y
}')
plot_dag_custom(dag)
```

![](data-types_files/figure-html/dag-1.png)

Adjusting for `Z` closes the backdoor path. Nothing in this step depends
on the type of any variable.

``` r

dag_paths_table(dag, adjusted = TRUE)
```

| Paths X → Y                             | Status |
|-----------------------------------------|--------|
| X → Y                                   | Open   |
| X ← Z → Y                               | Closed |
| Adjusted for minimal adjustment set: Z. |        |

## 2. Simulate three outcome types

Two arguments of
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
set the data types:

- `outcome_type` is `"continuous"`, `"binary"` or `"poisson"` (or
  `"both"`, for a continuous and a binary version of the outcome).
- `binary_nodes` and `poisson_nodes` name any other variables that are
  binary or counts. The rest are continuous.

Here the exposure is binary, the confounder is continuous, and every
path coefficient is 0.5.

``` r

types <- c("continuous", "binary", "poisson")
b <- list(b_Z_X = 0.5, b_Z_Y = 0.5, b_X_Y = 0.5)

sim_code <- lapply(setNames(types, types), function(type) {
  dag_to_sim_script(dag, n = 10000, seed = 16, binary_nodes = "X",
                    outcome_type = type, coefficients = b)
})
cat(sim_code$poisson)
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1e+04
#> 
#> # --- 1. Path Coefficients ---
#> b_Z_X <- 0.5
#> b_X_Y <- 0.5
#> b_Z_Y <- 0.5
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: Z
#> Z <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous binary variable: X (using plogis)
#> X <- rbinom(n, size = 1, prob = plogis(0.5 + Z * b_Z_X))
#> 
#> # Endogenous count variable: Y (Poisson, using exp)
#> Y <- rpois(n, lambda = exp(0.5 + X * b_X_Y + Z * b_Z_Y))
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   Z = Z,
#>   X = X,
#>   Y = Y
#> )
#> 
#> # Preview simulated data
#> head(d)
```

The three scripts differ only in the line that draws `Y`:

``` r

for (code in sim_code) cat(grep("^Y <-", strsplit(code, "\n")[[1]], value = TRUE), "\n")
#> Y <- X * b_X_Y + Z * b_Z_Y + rnorm(n, 0, 1) 
#> Y <- rbinom(n, size = 1, prob = plogis(0.5 + X * b_X_Y + Z * b_Z_Y)) 
#> Y <- rpois(n, lambda = exp(0.5 + X * b_X_Y + Z * b_Z_Y))
```

The parents of `Y` are combined in the same way each time, as
`X * b_X_Y + Z * b_Z_Y`. What differs is how that sum becomes an
outcome:

| Outcome | The sum is | Turned into an outcome by |
|:---|:---|:---|
| Continuous | the mean of `Y` | adding Gaussian noise |
| Binary | the log odds that `Y` = 1 (plus 0.5) | [`plogis()`](https://rdrr.io/r/stats/Logistic.html), then [`rbinom()`](https://rdrr.io/r/stats/Binomial.html) |
| Count | the log of the mean of `Y` (plus 0.5) | [`exp()`](https://rdrr.io/r/base/Log.html), then [`rpois()`](https://rdrr.io/r/stats/Poisson.html) |

Each script is run in its own environment. They share a seed, and `Y` is
drawn last, so `Z` and `X` are identical in all three data sets.

``` r

simulate <- function(code) {
  env <- new.env()
  capture.output(eval(parse(text = code), envir = env))
  env$d
}
data_sets <- lapply(sim_code, simulate)

identical(data_sets$continuous[c("Z", "X")], data_sets$poisson[c("Z", "X")])
#> [1] TRUE
```

``` r

# Share of units at each value of Y (continuous outcomes in bins of 0.5)
shares <- do.call(rbind, lapply(types, function(type) {
  d <- data_sets[[type]]
  width <- if (type == "continuous") 0.5 else 1
  y <- round(d$Y / width) * width
  tab <- as.data.frame(prop.table(table(y = y, X = d$X), margin = 2))
  data.frame(type = factor(type, types), y = as.numeric(as.character(tab$y)),
             X = tab$X, share = tab$Freq, width = 0.9 * width)
}))
ggplot(shares, aes(x = y, y = share, fill = X)) +
  geom_col(aes(width = width), position = "dodge") +
  facet_wrap(~ type, scales = "free") +
  labs(x = "Y", y = "Share of units") +
  theme_minimal() +
  theme(legend.position = "bottom")
```

![](data-types_files/figure-html/outcomes-plot-1.png)

## 3. One coefficient, three effects

`b_X_Y` is 0.5 in all three simulations, but the average effect of `X`
on `Y` is not. The average effect is the mean of `Y` if everyone had `X`
= 1, minus the mean if everyone had `X` = 0. Because `Z` is a standard
normal variable, it can be worked out exactly by averaging over `Z`:

``` r

# How the sum of the parents' effects becomes the mean of Y. (The continuous
# outcome has no 0.5 intercept, but that cancels out of the difference.)
mean_of_y <- list(continuous = identity, binary = plogis, poisson = exp)

true_effect <- function(type, b_X_Y = 0.5, b_Z_Y = 0.5) {
  f <- mean_of_y[[type]]
  integrate(function(z) {
    (f(0.5 + b_X_Y + b_Z_Y * z) - f(0.5 + b_Z_Y * z)) * dnorm(z)
  }, -8, 8)$value
}
round(sapply(types, true_effect), 3)
#> continuous     binary    poisson 
#>      0.500      0.105      1.212
```

- For the **continuous** outcome, the effect is the coefficient: 0.5.
- For the **binary** outcome, it is a *risk difference* of about 0.10.
  The coefficient is a log odds ratio.
- For the **count** outcome, it is a *difference in mean counts* of
  about 1.21. The coefficient is a log rate ratio, so `X` multiplies
  each unit’s mean count by `exp(0.5)`, about 1.65.

So coefficients cannot be compared across data types. A path of 0.5 is
not “the same size” for a count as for a continuous variable.

### The effect also varies from unit to unit

For a continuous outcome, `X` adds 0.5 for everyone. For the others, the
effect on a unit depends on where it starts, and so on its value of `Z`:

``` r

z <- seq(-3, 3, by = 0.05)
unit_effects <- do.call(rbind, lapply(types, function(type) {
  f <- mean_of_y[[type]]
  data.frame(type = factor(type, types), z = z,
             effect = f(0.5 + 0.5 + 0.5 * z) - f(0.5 + 0.5 * z))
}))
averages <- data.frame(type = factor(types, types),
                       effect = sapply(types, true_effect))
ggplot(unit_effects, aes(x = z, y = effect)) +
  geom_line(linewidth = 1) +
  geom_hline(data = averages, aes(yintercept = effect), linetype = "dashed") +
  facet_wrap(~ type, scales = "free_y") +
  expand_limits(y = 0) +
  labs(x = "Z", y = "Effect of X on the mean of Y") +
  theme_minimal()
```

![](data-types_files/figure-html/effects-plot-1.png)

The dashed lines mark the average effects. The effect on a probability
shrinks as the probability nears 0 or 1, because there is less room to
move. The effect on a count keeps growing, because `X` multiplies a
larger mean.

None of these simulations has an interaction in it: `X` and `Z` add up
on the log odds or log scale. The variation comes from the data type
alone. It also means that the average effect depends on who is in the
population. With a different distribution of `Z`, the binary and count
effects would change even though every coefficient stayed the same.

## 4. Estimate the effect

Tell the estimation functions what the outcome is with the same
`outcome_type`:

| `outcome_type` | G-computation model | G-computation gives | IPW model | `ipw_estimate` is |
|:---|:---|:---|:---|:---|
| `"continuous"` | [`lm()`](https://rdrr.io/r/stats/lm.html) | difference in means | weighted [`lm()`](https://rdrr.io/r/stats/lm.html) | difference in means |
| `"binary"` | logistic [`glm()`](https://rdrr.io/r/stats/glm.html) | risk difference | weighted `quasibinomial` | marginal log odds ratio |
| `"poisson"` | Poisson [`glm()`](https://rdrr.io/r/stats/glm.html) | difference in mean counts | weighted `quasipoisson` | marginal log rate ratio |

G-computation predicts outcomes and then compares them, so it always
gives an effect on the outcome’s own scale. The IPW scripts report a
coefficient, which is on the model’s scale. For a count outcome the
script also stores the difference in mean counts, `ipw_difference`; for
a binary outcome, the weighted model’s predictions give the risk
difference, as below.

``` r

estimate <- function(d, type) {
  env <- new.env()
  env$d <- d
  capture.output({
    eval(parse(text = emit_gcomputation_script(dag, outcome_type = type,
                                               include_bootstrap = FALSE)), envir = env)
    eval(parse(text = emit_ipw_script(dag, outcome_type = type,
                                      include_bootstrap = FALSE)), envir = env)
  })
  ipw_means <- predict(env$msm_fit, newdata = data.frame(X = c(0, 1)), type = "response")
  data.frame(gcomp = env$ate_point_estimate,
             ipw = ipw_means[[2]] - ipw_means[[1]],
             ipw_estimate = env$ipw_estimate)
}

results <- do.call(rbind, lapply(types, function(type) {
  d <- data_sets[[type]]
  cbind(outcome = type, true_effect = true_effect(type),
        unadjusted = mean(d$Y[d$X == 1]) - mean(d$Y[d$X == 0]),
        estimate(d, type))
}))
knitr::kable(results, digits = 3)
```

| outcome    | true_effect | unadjusted | gcomp |   ipw | ipw_estimate |
|:-----------|------------:|-----------:|------:|------:|-------------:|
| continuous |       0.500 |      0.741 | 0.510 | 0.508 |        0.508 |
| binary     |       0.105 |      0.161 | 0.114 | 0.112 |        0.503 |
| poisson    |       1.212 |      1.709 | 1.188 | 1.193 |        0.491 |

`gcomp` and `ipw` are on the scale of the true effect, and both are
close to it for every data type. The unadjusted difference is confounded
every time. `ipw_estimate` is the coefficient, and matches the true
effect only for the continuous outcome.

### Using the wrong outcome type

The default is `"continuous"`, which fits a linear model. Here it is
used on the counts, for 100 simulated data sets:

``` r

linear_on_counts <- sapply(1:100, function(seed) {
  d <- simulate(dag_to_sim_script(dag, n = 2000, seed = seed, binary_nodes = "X",
                                  outcome_type = "poisson", coefficients = b))
  c(linear  = estimate(d, "continuous")$gcomp,
    poisson = estimate(d, "poisson")$gcomp)
})
round(c(true = true_effect("poisson"), rowMeans(linear_on_counts)), 3)
#>    true  linear poisson 
#>   1.212   1.112   1.208
```

The adjustment set is right, but the linear model’s estimate is too
small on average. It assumes that `X` adds the same amount for everyone,
when the effect here grows with `Z`. A valid adjustment set removes
confounding; it does not fix a model with the wrong shape.

IPW depends less on this choice. Its outcome model contains only the
binary exposure, so a linear and a Poisson model both reproduce the two
weighted means. It relies on the model for the exposure instead.

## 5. Odds ratios change when you adjust, even without confounding

It is common to look for confounding by checking whether a coefficient
moves when a variable is added. This works for differences in means and
for rate ratios, but not for odds ratios. Below, `Z` strongly affects
`Y` but has no effect on `X` (`b_Z_X = 0`), so there is no confounding
at all:

``` r

families <- list(continuous = gaussian(), binary = binomial(), poisson = poisson())
coefs <- t(sapply(types, function(type) {
  d <- simulate(dag_to_sim_script(
    dag, n = 50000, seed = 16, binary_nodes = "X", outcome_type = type,
    coefficients = list(b_Z_X = 0, b_X_Y = 1, b_Z_Y = if (type == "poisson") 1 else 2)))
  c(without_Z = coef(glm(Y ~ X, family = families[[type]], data = d))[["X"]],
    with_Z    = coef(glm(Y ~ X + Z, family = families[[type]], data = d))[["X"]])
}))
round(coefs, 2)
#>            without_Z with_Z
#> continuous      1.00   1.00
#> binary          0.62   1.01
#> poisson         0.99   1.00
```

All three true coefficients are 1. The continuous and count models give
about 1 with or without `Z`. The logistic model gives about 1 with `Z`
and much less without it, and neither is wrong: the first is the odds
ratio *among units with the same `Z`*, and the second is the odds ratio
*in the whole population*. Odds ratios do not average the way
differences and rate ratios do (they are *noncollapsible*).

This is why an IPW log odds ratio should not be expected to equal
`b_X_Y`, and why *dagon*’s G-computation scripts and reports compare
risk differences.

## 6. Counts need smaller coefficients

The default for every path coefficient is 1, which suits a continuous or
binary outcome. For a count, each path multiplies: a coefficient of 1
multiplies the mean by 2.7 for every unit of the parent, and several
parents multiply together. The table repeats the count simulation 100
times, with every coefficient set to 0.25, 0.5 and 1:

``` r

count_runs <- function(size) {
  runs <- sapply(1:100, function(seed) {
    d <- simulate(dag_to_sim_script(
      dag, n = 2000, seed = seed, binary_nodes = "X", outcome_type = "poisson",
      coefficients = list(b_Z_X = size, b_Z_Y = size, b_X_Y = size)))
    est <- estimate(d, "poisson")
    c(median(d$Y), max(d$Y), est$gcomp, est$ipw)
  })
  data.frame(coefficients = size,
             median_count = median(runs[1, ]),
             typical_max = median(runs[2, ]),
             true_effect = true_effect("poisson", size, size),
             gcomp_mean = mean(runs[3, ]), gcomp_sd = sd(runs[3, ]),
             ipw_mean = mean(runs[4, ]), ipw_sd = sd(runs[4, ]))
}
knitr::kable(do.call(rbind, lapply(c(0.25, 0.5, 1), count_runs)), digits = 2)
```

| coefficients | median_count | typical_max | true_effect | gcomp_mean | gcomp_sd | ipw_mean | ipw_sd |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 0.25 | 2 | 9 | 0.48 | 0.48 | 0.06 | 0.48 | 0.06 |
| 0.50 | 2 | 18 | 1.21 | 1.21 | 0.08 | 1.21 | 0.09 |
| 1.00 | 3 | 132 | 4.67 | 4.67 | 0.17 | 4.70 | 0.36 |

With coefficients of 1, half the units have a count of about 3 or less
while the largest is usually over 100. Both estimators are still right
on average, but IPW varies much more from sample to sample, because a
few units with very large counts and large weights can dominate.
Coefficients of 0.5 or less usually give more realistic counts.

### Counts that affect other counts

A count can be large, so even a modest coefficient on it can make
another count explode.
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
warns when one count affects another by more than 0.25 on the log scale,
adding up the direct path and any paths through continuous variables:

``` r

chain <- dag_to_sim_script("dag { X -> M -> Y }", n = 2000, outcome_type = "poisson",
                           poisson_nodes = "M",
                           coefficients = list(b_X_M = 0.5, b_M_Y = 1))
#> Warning: A count that affects another count can make it extremely large.
#> Consider smaller `coefficients`, so that the effect is 0.25 or less, for: M on
#> Y.
range(simulate(chain)$Y)
#> [1]       0 1982537

gentle <- dag_to_sim_script("dag { X -> M -> Y }", n = 2000, outcome_type = "poisson",
                            poisson_nodes = "M",
                            coefficients = list(b_X_M = 0.5, b_M_Y = 0.1))
range(simulate(gentle)$Y)
#> [1] 0 8
```

[`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
goes further, and stops with an error if the simulated counts are too
large to model.

## 7. Poisson models can be too confident

A Poisson distribution has no separate variance: it equals the mean. In
a linear model, causes of the outcome that are left out simply add to
the residual variance, which the model estimates. A Poisson model has
nowhere to put them.

Here `W` also affects `Y`. It is not a confounder, so the adjustment set
is still `Z`, and leaving `W` out causes no bias:

``` r

dag_w <- "dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y; W -> Y }"
adjustmentSets(dag_w)
#> { Z }

simulate_w <- function(seed) {
  simulate(dag_to_sim_script(dag_w, n = 1000, seed = seed, binary_nodes = "X",
                             outcome_type = "poisson",
                             coefficients = c(b, b_W_Y = 1)))
}
covers <- function(fit) {
  est <- coef(summary(fit))["X", 1:2]
  abs(est[[1]] - 0.5) < 1.96 * est[[2]]
}
runs <- sapply(1:200, function(seed) {
  d <- simulate_w(seed)
  fit <- glm(Y ~ X + Z, family = poisson, data = d)
  c(estimate       = coef(fit)[["X"]],
    poisson_covers = covers(fit),
    quasi_covers   = covers(update(fit, family = quasipoisson)))
})
round(rowMeans(runs), 2)
#>       estimate poisson_covers   quasi_covers 
#>           0.50           0.58           0.95
```

The average estimate is right (0.5), but the Poisson model’s 95%
intervals contain the true value far less than 95% of the time. The
extra variation is called *overdispersion*. A `quasipoisson` model
estimates it, and its intervals behave properly here.

In practice:

- Use the **bootstrapped** intervals in the G-computation and IPW
  scripts. They resample the data, so they do not rely on the Poisson
  variance.
- Treat **Bayesian** Poisson intervals with the same caution as the
  frequentist ones. If the data are overdispersed, consider a negative
  binomial model (`family = brms::negbinomial()`).

A mediator that is left out of the model, as it should be for the total
effect, also adds variation in this way.

## 8. Data types of the other variables

**The confounder.** Changing the type of `Z` does not change the
adjustment set, but it changes the distribution of `Z`, and with it the
true effect on a count or binary outcome:

``` r

z_types <- list(continuous = list(),
                binary     = list(binary_nodes = c("X", "Z")),
                count      = list(poisson_nodes = "Z"))
# Average of exp(0.5 * Z) when Z is N(0, 1), Bernoulli(0.5) or Poisson(1)
mean_exp_z <- c(continuous = exp(0.5^2 / 2),
                binary     = mean(exp(0.5 * 0:1)),
                count      = exp(exp(0.5) - 1))

z_results <- do.call(rbind, lapply(names(z_types), function(z_type) {
  settings <- modifyList(list(dag = dag, n = 10000, seed = 16, binary_nodes = "X",
                              outcome_type = "poisson",
                              coefficients = list(b_Z_X = 0.5, b_X_Y = 0.5, b_Z_Y = 0.5)),
                         z_types[[z_type]])
  # The count Z affects a count Y by more than 0.25, which gives a warning
  d <- simulate(suppressWarnings(do.call(dag_to_sim_script, settings)))
  data.frame(confounder = z_type,
             true_effect = (exp(1) - exp(0.5)) * mean_exp_z[[z_type]],
             estimate(d, "poisson")[c("gcomp", "ipw")])
}))
knitr::kable(z_results, digits = 2)
```

| confounder | true_effect | gcomp |  ipw |
|:-----------|------------:|------:|-----:|
| continuous |        1.21 |  1.19 | 1.19 |
| binary     |        1.42 |  1.42 | 1.42 |
| count      |        2.05 |  2.09 | 2.19 |

**The exposure.** IPW needs a binary exposure, since its weights come
from the probability of being exposed. With a continuous or count
exposure,
[`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
leaves it out, and G-computation compares `X` = 1 with `X` = 0. For a
count or binary outcome that one step is not the whole story: going from
1 to 2 has a different effect.

**A mediator.** When `X`, the mediators and `Y` are all continuous (or
`X` is binary), the total effect is the sum of the products of the
coefficients along each causal path, as in
[`vignette("classic-mediator")`](https://bjklab.github.io/dagon/articles/classic-mediator.md).
A binary or count mediator or outcome breaks that rule.
[`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
then finds the true effect by simulating the DAG twice, with everyone’s
`X` set to 1 and to 0.

## 9. Bayesian estimation with brms

The same choice is made in *brms* with `family`. Each model adjusts for
`Z` and uses the first 2,000 rows of its data set. Each fit is saved in
`vignettes/brms-fits/` and reloaded when the vignette is rebuilt, so
Stan only runs again if the data, formula, prior or Stan code change.

``` r

fit_brm <- function(type) {
  dir.create("brms-fits", showWarnings = FALSE)
  family <- switch(type, continuous = gaussian(), binary = brms::bernoulli(),
                   poisson = poisson())
  brms::brm(Y ~ X + Z, data = head(data_sets[[type]], 2000), family = family,
            prior = brms::prior(normal(0, 2), class = "b"),
            chains = 2, cores = 2, iter = 2000, seed = 16,
            refresh = 0, silent = 2,
            # Save the fit and reload it on later builds
            file = file.path("brms-fits", paste0("data-types-", type)),
            file_refit = "on_change")
}
fits <- lapply(setNames(types, types), fit_brm)

# The coefficient of X: a difference, a log odds ratio and a log rate ratio
round(t(sapply(fits, function(fit) brms::fixef(fit)["X", ])), 2)
#>            Estimate Est.Error Q2.5 Q97.5
#> continuous     0.54      0.05 0.45  0.63
#> binary         0.42      0.10 0.23  0.61
#> poisson        0.47      0.03 0.40  0.53
```

The three coefficients are all estimates of 0.5. Bayesian G-computation
turns them into effects on the scale of each outcome.
`posterior_epred()` gives predicted means, probabilities or mean counts,
depending on the family, so the same code works for all three.

``` r

posterior_ate <- function(fit) {
  ey1 <- brms::posterior_epred(fit, newdata = transform(fit$data, X = 1))
  ey0 <- brms::posterior_epred(fit, newdata = transform(fit$data, X = 0))
  rowMeans(ey1 - ey0)
}
ate_draws <- do.call(rbind, lapply(types, function(type) {
  data.frame(type = factor(type, types), ate = posterior_ate(fits[[type]]))
}))

ggplot(ate_draws, aes(x = ate)) +
  geom_density(linewidth = 1, outline.type = "upper", trim = TRUE) +
  geom_vline(data = averages, aes(xintercept = effect), linetype = "dashed") +
  facet_wrap(~ type, scales = "free") +
  labs(x = "Posterior effect of X on Y", y = "Density") +
  theme_minimal()
```

![](data-types_files/figure-html/brms-gcomp-1.png)

The dashed lines mark the true effects. The three panels have different
scales: a difference in means, a risk difference and a difference in
mean counts.

## Summary

- The adjustment set comes from the DAG and is the same for every data
  type.
- The same path coefficient means a different effect for each type: a
  difference in means, a log odds ratio or a log rate ratio. Compare
  effects on the outcome’s own scale, and not across types.
- For binary and count outcomes the effect varies between units, so the
  average depends on the population.
- Set `outcome_type` in the estimation functions to match the data. The
  right adjustment set does not rescue the wrong model.
- Odds ratios change when a cause of the outcome is adjusted for, even
  without confounding.
- Use smaller coefficients for counts, above all when one count affects
  another, and do not rely on Poisson standard errors when causes of the
  outcome are left out.

`dag_to_report(dag, outcome_type = "poisson")` writes a full report for
one data type, with every step above.
