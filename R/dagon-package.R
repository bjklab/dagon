#' @description
#' Draws causal directed acyclic graphs (DAGs) and generates R scripts that
#' simulate synthetic data from them and estimate causal effects by
#' G-computation and inverse probability weighting (IPW), and tabulate the
#' open and closed paths between variables. The main functions are
#' [plot_dag_custom()], [dag_to_sim_script()], [emit_gcomputation_script()],
#' [emit_ipw_script()], and [dag_paths_table()].
#'
#' @references
#' Bendixen T, Purzycki BG (2026). *The Data Analyst's Guide to Cause and
#' Effect*, 1st edition. Sage.
#' Companion website: <https://theissbendixen.com/dag-book/>
#'
#' McElreath R (2020). *Statistical Rethinking: A Bayesian Course with Examples
#' in R and Stan*, 2nd edition. Chapman and Hall/CRC.
#' \doi{10.1201/9780429029608}.
#' Companion R package 'rethinking': <https://github.com/rmcelreath/rethinking>
#'
#' @keywords internal
"_PACKAGE"

## usethis namespace: start
## usethis namespace: end
NULL
