# Group-level confounding (Mundlak machine)

Individuals are often nested in groups, such as sites, schools or
hospitals. When an unobserved trait of the group causes both the
exposure and the outcome, it confounds their relationship, and because
it is unobserved, it cannot be adjusted for directly. Because the trait
is constant within each group, its effect on `X` is captured by the
group mean of `X`. Adding that group mean to the model is the Mundlak
device (Bendixen & Purzycki, 2026, Chapter 7; Mundlak, 1978).

This vignette starts from the DAG and works through each *dagon*
function: drawing the DAG, listing its paths, and simulating data. It
then estimates the effect with frequentist and Bayesian (*brms*) models,
including a multilevel Mundlak model.

``` r

library(dagon)
library(dagitty)
library(ggplot2)
```

## 1. Specify the DAG

`U` is an unobserved group-level trait. `Z` is an observed group-level
cause of `Y`. The DAG does not show the grouping itself, only which
variables vary by group (`U` and `Z`).

Each node’s `pos="x,y"` attribute sets where
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
draws it: the exposure `X` on the left, the outcome `Y` on the right,
and the other variables in between (a larger `y` is drawn higher).

``` r

mundlak_dag <- dagitty('dag {
  X [exposure, pos="0,0"]
  U [latent, pos="1,1"]
  Z [pos="1,-1"]
  Y [outcome, pos="2,0"]

  U -> X
  U -> Y
  Z -> Y
  X -> Y
}')
```

## 2. Draw the DAG

``` r

plot_dag_custom(mundlak_dag)
```

![](classic-mundlak_files/figure-html/plot-1.png)

## 3. Find open and closed paths

The backdoor path `X <- U -> Y` is open, and adjusting for the observed
`Z` does not close it.

``` r

dag_paths_table(mundlak_dag)
```

| Paths X -\> Y                             | Status |
|-------------------------------------------|--------|
| X -\> Y                                   | Open   |
| X \<- U -\> Y                             | Open   |
| Unadjusted (no variables conditioned on). |        |

``` r

dag_paths_table(mundlak_dag, adjustment_set = "Z")
```

| Paths X -\> Y    | Status |
|------------------|--------|
| X -\> Y          | Open   |
| X \<- U -\> Y    | Open   |
| Adjusted for: Z. |        |

`U` is latent, so no valid adjustment set exists. With
`adjusted = TRUE`,
[`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md)
warns and shows the unadjusted paths.

``` r

dag_paths_table(mundlak_dag, adjusted = TRUE)
#> Warning: No valid adjustment set exists for the effect of X on Y in this DAG;
#> showing unadjusted paths.
```

| Paths X -\> Y | Status |
|----|----|
| X -\> Y | Open |
| X \<- U -\> Y | Open |
| Unadjusted: no valid adjustment set exists (the effect is not identifiable by adjustment). |  |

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
  e.g. `coefficients = list(b_X_Y = 0.5, "U -> X" = 2)`. Each name is
  either a coefficient name from the script (`b_X_Y`) or the path itself
  (`"X -> Y"`). Paths you leave out keep the default of 1, and a name
  that is not a path in the DAG is an error. Use this to match the
  effect sizes of a real study, to make a bias larger or smaller, or to
  check that a method recovers effects other than 1.

[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md)
simulates independent rows, so it draws a separate `U` and `Z` for every
person. With default coefficients:

``` r

cat(dag_to_sim_script(mundlak_dag, n = 500, outcome_type = "continuous"))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 500
#> 
#> # --- 1. Path Coefficients ---
#> b_U_X <- 1.0
#> b_U_Y <- 1.0
#> b_X_Y <- 1.0
#> b_Z_Y <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: Z
#> Z <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Exogenous continuous variable: U
#> U <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous continuous variable: X
#> X <- U * b_U_X + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: Y
#> Y <- U * b_U_Y + X * b_X_Y + Z * b_Z_Y + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   Z = Z,
#>   U = U,
#>   X = X,
#>   Y = Y
#> )
#> 
#> # Preview simulated data
#> head(d)
```

With user-supplied coefficients, here the book’s effect of `X` on `Y`
(0.5):

``` r

cat(dag_to_sim_script(mundlak_dag, n = 500, outcome_type = "continuous",
                      coefficients = list(b_X_Y = 0.5)))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 500
#> 
#> # --- 1. Path Coefficients ---
#> b_U_X <- 1.0
#> b_U_Y <- 1.0
#> b_X_Y <- 0.5
#> b_Z_Y <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: Z
#> Z <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Exogenous continuous variable: U
#> U <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous continuous variable: X
#> X <- U * b_U_X + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: Y
#> Y <- U * b_U_Y + X * b_X_Y + Z * b_Z_Y + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   Z = Z,
#>   U = U,
#>   X = X,
#>   Y = Y
#> )
#> 
#> # Preview simulated data
#> head(d)
```

### Simulating grouped data

For grouped data, the script is adapted by hand: `U` and `Z` are drawn
once per group, then given to everyone in that group. As in the book’s
simulation, there are 500 people in 30 groups. The function below uses
the same coefficient names, and takes the same kind of named list:
coefficients not listed are 1.

``` r

simulate_groups <- function(coefficients = list(), n_groups = 30, n = 500,
                            seed = 16) {
  b <- modifyList(list(b_U_X = 1, b_U_Y = 1, b_Z_Y = 1, b_X_Y = 1),
                  coefficients)
  set.seed(seed)
  G <- sample(seq_len(n_groups), n, replace = TRUE)  # group membership
  U <- rnorm(n_groups)                               # unobserved group trait
  Z <- rnorm(n_groups)                               # observed group trait

  d <- data.frame(G = G, Z = Z[G])
  d$X <- U[G] * b$b_U_X + rnorm(n)
  d$Y <- d$X * b$b_X_Y + U[G] * b$b_U_Y + d$Z * b$b_Z_Y + rnorm(n)

  # The Mundlak term: the group mean of the exposure
  d$Xbar <- ave(d$X, d$G)
  d
}
```

### Default coefficients

All path coefficients are 1, so the true effect of `X` on `Y` is 1.

``` r

d <- simulate_groups()
head(d)
#>    G          Z           X          Y        Xbar
#> 1  1 -1.9306679  1.40036097 -0.1229792  0.82954259
#> 2 27  0.9522224  1.93198339  2.7954947  1.11424209
#> 3 29  0.4931587  2.01838741  3.6627942  1.17496793
#> 4 15 -1.2509066  0.48515160 -3.1448603 -0.14037825
#> 5 11  0.6098214 -1.16864400 -1.2393064 -0.09247237
#> 6  8 -0.7490071  0.02396852 -1.8772854  0.18063808
```

### User-supplied coefficients

With the book’s effect of `X` on `Y` (0.5) and a stronger effect of the
group confounder on the exposure (`U -> X` = 2), the naive estimate is
still biased, and the Mundlak estimate recovers the true effect of 0.5.

``` r

d_custom <- simulate_groups(list(b_X_Y = 0.5, b_U_X = 2))
c(naive   = coef(lm(Y ~ X + Z, data = d_custom))[["X"]],
  mundlak = coef(lm(Y ~ X + Xbar + Z, data = d_custom))[["X"]])
#>     naive   mundlak 
#> 0.8697394 0.5053032
```

The rest of this vignette uses `d`, the data simulated with the default
coefficients.

## 5. Frequentist estimation

### What the DAG-based scripts can and cannot do

[`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md)
warns that no valid adjustment set exists. The script it writes adjusts
for nothing, so its estimate is confounded by `U`.

``` r

gcomp_code <- emit_gcomputation_script(mundlak_dag, include_bootstrap = FALSE)
#> Warning: No valid adjustment set exists for the effect of X on Y in this DAG;
#> the generated script does not adjust for confounding, so its estimate is
#> biased.
eval(parse(text = gcomp_code))
#> Estimated Marginal ATE (G-computation): 1.594366
```

### Naive, fixed effects and Mundlak regressions

- **Naive** (`Y ~ X + Z`): biased, because `X <- U -> Y` is open.
- **Fixed effects** (`Y ~ X + factor(G)`): one intercept per group
  absorbs `U`, but it also absorbs `Z`, whose effect can no longer be
  estimated.
- **Mundlak** (`Y ~ X + Xbar + Z`): the group mean `Xbar` absorbs the
  part of `X` that `U` explains. The coefficient on `X` equals the
  fixed-effects estimate, and `Z` stays in the model.

``` r

fits <- list(
  "Naive: Y ~ X + Z"             = lm(Y ~ X + Z, data = d),
  "Fixed effects: Y ~ X + G"     = lm(Y ~ X + factor(G), data = d),
  "Mundlak: Y ~ X + Xbar + Z"    = lm(Y ~ X + Xbar + Z, data = d)
)
t(sapply(fits, function(f) c(estimate = coef(f)[["X"]], confint(f)["X", ])))
#>                           estimate     2.5 %   97.5 %
#> Naive: Y ~ X + Z          1.392211 1.3071562 1.477266
#> Fixed effects: Y ~ X + G  1.005303 0.9139945 1.096612
#> Mundlak: Y ~ X + Xbar + Z 1.005303 0.9118771 1.098729
```

## 6. Bayesian estimation with brms

The book fits these models with *brms*. A multilevel model with a random
intercept for each group partly pools the group intercepts. Without the
Mundlak term it can still be biased, because the random intercepts are
assumed to be unrelated to `X`. Adding `Xbar` removes that bias.

Each fit is saved in `vignettes/brms-fits/` and reloaded when the
vignette is rebuilt, so Stan only runs again if the data, formula, prior
or Stan code change.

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

bfit_naive   <- fit_brm(Y ~ X + Z, d, "mundlak-naive")
bfit_ranef   <- fit_brm(Y ~ X + Z + (1 | G), d, "mundlak-ranef")
bfit_mundlak <- fit_brm(Y ~ X + Xbar + Z + (1 | G), d, "mundlak-mundlak")
brms::fixef(bfit_mundlak)
#>             Estimate  Est.Error       Q2.5      Q97.5
#> Intercept -0.1096352 0.06587855 -0.2341133 0.02009787
#> X          1.0044948 0.04630937  0.9149601 1.09294394
#> Xbar       1.0021126 0.09414973  0.8097781 1.18132377
#> Z          0.9553972 0.05515467  0.8480243 1.06266755
```

`X` is continuous here, so its effect is the coefficient `b_X`, and its
posterior draws are compared directly.

``` r

b_x_draws <- function(fit) brms::as_draws_df(fit)$b_X

ate_draws <- rbind(
  data.frame(model = "Naive: Y ~ X + Z", ate = b_x_draws(bfit_naive)),
  data.frame(model = "Random intercepts: + (1 | G)", ate = b_x_draws(bfit_ranef)),
  data.frame(model = "Mundlak: + Xbar + (1 | G)", ate = b_x_draws(bfit_mundlak))
)
aggregate(ate ~ model, data = ate_draws,
          FUN = function(x) round(quantile(x, c(0.025, 0.5, 0.975)), 2))
#>                          model ate.2.5% ate.50% ate.97.5%
#> 1    Mundlak: + Xbar + (1 | G)     0.91    1.00      1.09
#> 2             Naive: Y ~ X + Z     1.31    1.39      1.48
#> 3 Random intercepts: + (1 | G)     0.96    1.06      1.15
```

``` r

ggplot(ate_draws, aes(x = ate, colour = model)) +
  geom_density(linewidth = 1, key_glyph = "path", outline.type = "upper", trim = TRUE) +
  geom_vline(xintercept = 1, linetype = "dashed") +
  labs(x = "Posterior coefficient of X", y = "Density", colour = NULL) +
  theme_minimal() +
  theme(legend.position = "bottom")
```

![](classic-mundlak_files/figure-html/brms-plot-1.png)

The naive posterior is centered well above 1. The random-intercepts
posterior is closer to the truth, because partial pooling absorbs much
of each group’s confounding, but it can still be pulled towards the
naive estimate: how far depends on the group sizes and on how much `U`
varies between groups. The Mundlak posterior is centered near the true
effect, and the model still estimates the effect of `Z`.

## Summary

- An unobserved group-level confounder leaves `X <- U -> Y` open, and no
  valid adjustment set exists in the DAG.
- `U` is constant within groups, so the within-group variation in `X` is
  not confounded by it. The group mean `Xbar` absorbs the between-group
  part.
- The Mundlak model, frequentist or Bayesian multilevel, recovers the
  true effect while still estimating group-level covariates such as `Z`.

## References

- Bendixen T, Purzycki BG (2026). *The Data Analyst’s Guide to Cause and
  Effect*. Sage. Chapter 7, “Multilevel Modelling and Mundlak’s Legacy”.
  <https://theissbendixen.com/dag-book/chapter-7.html>
- Mundlak Y (1978). On the pooling of time series and cross section
  data. *Econometrica*, 46(1), 69-85. <https://doi.org/10.2307/1913646>
