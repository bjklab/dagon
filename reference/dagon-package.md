# dagon: Plotting and Simulating Data from Causal DAGs

Draws causal directed acyclic graphs (DAGs) and generates R scripts that
simulate synthetic data from them and estimate causal effects by
G-computation and inverse probability weighting (IPW), and tabulate the
open and closed paths between variables. The main functions are
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
[`dag_to_sim_script()`](https://bjklab.github.io/dagon/reference/dag_to_sim_script.md),
[`emit_gcomputation_script()`](https://bjklab.github.io/dagon/reference/emit_gcomputation_script.md),
[`emit_ipw_script()`](https://bjklab.github.io/dagon/reference/emit_ipw_script.md),
and
[`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md).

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

Useful links:

- <https://bjklab.github.io/dagon/>

- <https://github.com/bjklab/dagon>

- Report bugs at <https://github.com/bjklab/dagon/issues>

## Author

**Maintainer**: Brendan J. Kelly <brendank@upenn.edu> \[copyright
holder\]

Authors:

- Brendan J. Kelly <brendank@upenn.edu> \[copyright holder\]
