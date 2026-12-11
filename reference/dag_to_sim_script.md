# Generate Simulation Script Text from a DAG

Writes an executable R script that simulates synthetic data consistent
with a causal DAG. Follows the conventions in "The Data Analyst's Guide
to Cause and Effect" (Bendixen & Purzycki, 2026;
<https://theissbendixen.com/dag-book/>), in the style of the simulations
in McElreath's 'rethinking' package
(<https://github.com/rmcelreath/rethinking>): variables are simulated in
topological order, each causal path gets a named coefficient
(`b_<parent>_<child>`), continuous variables receive additive Gaussian
noise, binary variables are drawn with
[`stats::rbinom()`](https://rdrr.io/r/stats/Binomial.html) using
[`stats::plogis()`](https://rdrr.io/r/stats/Logistic.html) as the
inverse link, and counts are drawn with
[`stats::rpois()`](https://rdrr.io/r/stats/Poisson.html) using
[`exp()`](https://rdrr.io/r/base/Log.html) as the inverse link.

## Usage

``` r
dag_to_sim_script(
  dag,
  n = 10000,
  seed = 16,
  binary_nodes = character(0),
  outcome_type = c("both", "continuous", "binary", "poisson"),
  coefficients = NULL,
  poisson_nodes = character(0)
)
```

## Arguments

- dag:

  A `dagitty` object, or a character string specifying a DAG in dagitty
  syntax.

- n:

  Sample size to include in the generated script (default: 1e4).

- seed:

  Random seed to set in the generated script (default: 16).

- binary_nodes:

  Character vector of variable names to treat as binary.

- outcome_type:

  One of `"both"`, `"continuous"`, `"binary"`, or `"poisson"` (a count).
  Controls how designated outcomes are simulated. With `"both"`, each
  outcome `Y` is written twice: as `Y_cont` (continuous) and `Y_bin`
  (binary); if `Y` has descendants in the DAG, they are simulated from
  `Y_cont`.

- coefficients:

  Optional named list (or named numeric vector) of path coefficients.
  Each name is either the coefficient's name in the script,
  `b_<parent>_<child>` (e.g. `b_X_Y`), or the path itself,
  `"<parent> -> <child>"` (e.g. `"X -> Y"`); each value is a single
  finite number. Paths not listed keep the default coefficient of 1. A
  name that does not match a directed path in the DAG is an error.

- poisson_nodes:

  Character vector of variable names to treat as counts, drawn from a
  Poisson distribution. An outcome listed here is a count even with
  `outcome_type = "both"` or `"continuous"`. A variable cannot be in
  both `binary_nodes` and `poisson_nodes`.

## Value

A single character string containing the executable R simulation script.
Use [`cat()`](https://rdrr.io/r/base/cat.html) to print it,
[`writeLines()`](https://rdrr.io/r/base/writeLines.html) to save it, or
`eval(parse(text = ...))` to run it; running it creates a data frame
`d`.

## Count (Poisson) variables

A variable's parents act on a count through its log mean, so their
effects multiply: with a path coefficient of 1 (the default), a one-unit
increase in a parent multiplies the mean count by `exp(1)`, about 2.7.
Coefficients of 0.5 or less usually give more realistic counts. A count
that affects another count can make it extremely large, so a warning is
given when that effect, directly and through continuous variables, is
above 0.25 (the sum over those paths of the product of their
coefficients); set smaller ones with `coefficients`.

Outcomes are taken from variables marked `[outcome]` in the DAG; if none
are marked, sink nodes (nodes with no outgoing directed edges) are
treated as outcomes.

## References

Bendixen T, Purzycki BG (2026). *The Data Analyst's Guide to Cause and
Effect*, 1st edition. Sage. Companion website:
<https://theissbendixen.com/dag-book/>

McElreath R (2020). *Statistical Rethinking: A Bayesian Course with
Examples in R and Stan*, 2nd edition. Chapman and Hall/CRC.
[doi:10.1201/9780429029608](https://doi.org/10.1201/9780429029608) .
Companion R package 'rethinking':
<https://github.com/rmcelreath/rethinking>

## Examples

``` r
# 1. Define DAG with dagitty syntax (declaring U as unobserved/latent)
dag_example <- dagitty::dagitty("dag {
  U [latent]
  X [exposure]
  Y [outcome]

  U -> X
  U -> Y
  X -> Y
}")

# 2. Generate a simulation script
sim_code <- dag_to_sim_script(
  dag = dag_example,
  n = 10000,
  seed = 16,
  outcome_type = "both"
)

# Print the generated R script text to console
cat(sim_code)
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1e+04
#> 
#> # --- 1. Path Coefficients ---
#> b_U_X <- 1.0
#> b_U_Y <- 1.0
#> b_X_Y <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: U
#> U <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous continuous variable: X
#> X <- U * b_U_X + rnorm(n, 0, 1)
#> 
#> # Outcome: Y (Continuous formulation)
#> Y_cont <- U * b_U_Y + X * b_X_Y + rnorm(n, 0, 1)
#> # Outcome: Y (Binary formulation using plogis)
#> Y_bin  <- rbinom(n, size = 1, prob = plogis(0.5 + U * b_U_Y + X * b_X_Y))
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   U = U,
#>   X = X,
#>   Y_cont = Y_cont,
#>   Y_bin = Y_bin
#> )
#> 
#> # Preview simulated data
#> head(d)

# Binary nodes and smaller samples
dag <- dagitty::dagitty("dag { Z -> X -> Y; Z -> Y }")
script <- dag_to_sim_script(dag, n = 500, binary_nodes = "Z")
cat(script)
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 500
#> 
#> # --- 1. Path Coefficients ---
#> b_Z_X <- 1.0
#> b_X_Y <- 1.0
#> b_Z_Y <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous binary variable: Z
#> Z <- rbinom(n, size = 1, prob = 0.5)
#> 
#> # Endogenous continuous variable: X
#> X <- Z * b_Z_X + rnorm(n, 0, 1)
#> 
#> # Outcome: Y (Continuous formulation)
#> Y_cont <- X * b_X_Y + Z * b_Z_Y + rnorm(n, 0, 1)
#> # Outcome: Y (Binary formulation using plogis)
#> Y_bin  <- rbinom(n, size = 1, prob = plogis(0.5 + X * b_X_Y + Z * b_Z_Y))
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   Z = Z,
#>   X = X,
#>   Y_cont = Y_cont,
#>   Y_bin = Y_bin
#> )
#> 
#> # Preview simulated data
#> head(d)

# Run the generated script in a fresh environment
env <- new.env()
eval(parse(text = script), envir = env)
#>   Z          X     Y_cont Y_bin
#> 1 1  0.6247171  1.9949577     1
#> 2 0 -0.1482541 -0.3646003     1
#> 3 0 -0.2238471  0.6814704     0
#> 4 0 -0.5073297 -0.9550846     1
#> 5 1  2.0103228  2.3145741     1
#> 6 0  1.6045192  2.3482931     1
head(env$d)
#>   Z          X     Y_cont Y_bin
#> 1 1  0.6247171  1.9949577     1
#> 2 0 -0.1482541 -0.3646003     1
#> 3 0 -0.2238471  0.6814704     0
#> 4 0 -0.5073297 -0.9550846     1
#> 5 1  2.0103228  2.3145741     1
#> 6 0  1.6045192  2.3482931     1

# --- More example DAGs ---
mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
                        U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"

# Single mediator: M is simulated after X and before Y
cat(dag_to_sim_script(mediator_dag, n = 1000, binary_nodes = "X"))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1000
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
#> # Outcome: Y (Continuous formulation)
#> Y_cont <- M * b_M_Y + X * b_X_Y + rnorm(n, 0, 1)
#> # Outcome: Y (Binary formulation using plogis)
#> Y_bin  <- rbinom(n, size = 1, prob = plogis(0.5 + M * b_M_Y + X * b_X_Y))
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   M = M,
#>   Y_cont = Y_cont,
#>   Y_bin = Y_bin
#> )
#> 
#> # Preview simulated data
#> head(d)

# Multiple mediators: each path gets its own coefficient (b_X_M1, b_M1_Y, ...)
cat(dag_to_sim_script(mediators_dag, n = 1000))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1000
#> 
#> # --- 1. Path Coefficients ---
#> b_X_M2 <- 1.0
#> b_X_M1 <- 1.0
#> b_M1_Y <- 1.0
#> b_M2_Y <- 1.0
#> b_X_Y <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: X
#> X <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous continuous variable: M2
#> M2 <- X * b_X_M2 + rnorm(n, 0, 1)
#> 
#> # Endogenous continuous variable: M1
#> M1 <- X * b_X_M1 + rnorm(n, 0, 1)
#> 
#> # Outcome: Y (Continuous formulation)
#> Y_cont <- M1 * b_M1_Y + M2 * b_M2_Y + X * b_X_Y + rnorm(n, 0, 1)
#> # Outcome: Y (Binary formulation using plogis)
#> Y_bin  <- rbinom(n, size = 1, prob = plogis(0.5 + M1 * b_M1_Y + M2 * b_M2_Y + X * b_X_Y))
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   M2 = M2,
#>   M1 = M1,
#>   Y_cont = Y_cont,
#>   Y_bin = Y_bin
#> )
#> 
#> # Preview simulated data
#> head(d)

# Collider: C is simulated from X and Y; because Y has a descendant, C is
# simulated from the continuous formulation of Y
cat(dag_to_sim_script(collider_dag, n = 1000))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1000
#> 
#> # --- 1. Path Coefficients ---
#> b_X_Y <- 1.0
#> b_X_C <- 1.0
#> b_Y_C <- 1.0
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: X
#> X <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Outcome: Y (Continuous formulation)
#> Y_cont <- X * b_X_Y + rnorm(n, 0, 1)
#> # Outcome: Y (Binary formulation using plogis)
#> Y_bin  <- rbinom(n, size = 1, prob = plogis(0.5 + X * b_X_Y))
#> # Y has descendants: they use the continuous formulation
#> Y <- Y_cont
#> 
#> # Endogenous continuous variable: C
#> C <- X * b_X_C + Y * b_Y_C + rnorm(n, 0, 1)
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   Y_cont = Y_cont,
#>   Y_bin = Y_bin,
#>   C = C
#> )
#> 
#> # Preview simulated data
#> head(d)

# M-bias: the unobserved U1 and U2 are simulated too, then M from both
cat(dag_to_sim_script(m_bias_dag, n = 1000, outcome_type = "continuous"))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1000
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
#> # Endogenous continuous variable: X
#> X <- U1 * b_U1_X + rnorm(n, 0, 1)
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

# Set path coefficients with a named list; unlisted paths stay at 1.
# Names can be coefficient names (b_X_M) or paths ("M -> Y").
cat(dag_to_sim_script(mediator_dag, n = 1000,
                      coefficients = list(b_X_M = 0.5, "M -> Y" = 2,
                                          b_X_Y = -0.25)))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1000
#> 
#> # --- 1. Path Coefficients ---
#> b_X_M <- 0.5
#> b_M_Y <- 2.0
#> b_X_Y <- -0.25
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous continuous variable: X
#> X <- rnorm(n, mean = 0, sd = 1)
#> 
#> # Endogenous continuous variable: M
#> M <- X * b_X_M + rnorm(n, 0, 1)
#> 
#> # Outcome: Y (Continuous formulation)
#> Y_cont <- M * b_M_Y + X * b_X_Y + rnorm(n, 0, 1)
#> # Outcome: Y (Binary formulation using plogis)
#> Y_bin  <- rbinom(n, size = 1, prob = plogis(0.5 + M * b_M_Y + X * b_X_Y))
#> 
#> # --- 3. Assemble Data Frame ---
#> d <- data.frame(
#>   X = X,
#>   M = M,
#>   Y_cont = Y_cont,
#>   Y_bin = Y_bin
#> )
#> 
#> # Preview simulated data
#> head(d)

# A count outcome and a count confounder, with smaller coefficients
cat(dag_to_sim_script("dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }",
                      n = 1000, binary_nodes = "X", poisson_nodes = "Z",
                      outcome_type = "poisson",
                      coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.2, b_Z_X = 0.3)))
#> # ==========================================================================
#> # Synthetic Data Simulation from DAG
#> # Conventions from 'The Data Analyst's Guide to Cause and Effect'
#> # ==========================================================================
#> 
#> set.seed(16)
#> n <- 1000
#> 
#> # --- 1. Path Coefficients ---
#> b_Z_X <- 0.3
#> b_X_Y <- 0.5
#> b_Z_Y <- 0.2
#> 
#> # --- 2. Data Generation in Topological Order ---
#> # Exogenous count variable: Z
#> Z <- rpois(n, lambda = 1)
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
