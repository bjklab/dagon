#' Plot a DAG with an effect drawn on its causal paths
#'
#' Draws the DAG with [plot_dag_custom()], with every edge on a causal
#' (directed) path from the exposure to the outcome coloured and sized by an
#' effect of the exposure on the outcome, such as a true effect or an
#' estimate: blue for a positive effect, red for a negative one, and wider for
#' a larger effect. Other edges are drawn thin and grey. [dag_to_report()]
#' reports use it to compare the true effect with Bayesian estimates.
#'
#' @param dag An object of class `dagitty`, or a character string specifying a
#'   DAG in dagitty syntax.
#' @param effect A single number: the effect of the exposure on the outcome.
#' @param exposure,outcome Names of the exposure and outcome. Default to the
#'   variables marked `[exposure]` and `[outcome]` in the DAG.
#' @param edge_max The size of effect drawn with the widest edges. Defaults
#'   to `abs(effect)`. Give several plots the same `edge_max` to draw their
#'   effects on the same scale.
#' @param ... Passed to [plot_dag_custom()], e.g. `node_labels` or
#'   `text_size`.
#'
#' @return A `ggplot` object. Add a title with [ggplot2::labs()].
#'
#' @examples
#' dag <- dagitty::dagitty('dag {
#'   X [exposure, pos="0,0"]
#'   M [pos="1,1"]
#'   Z [pos="1,-1"]
#'   Y [outcome, pos="2,0"]
#'   X -> M -> Y
#'   X -> Y
#'   Z -> X
#'   Z -> Y
#' }')
#'
#' # The causal paths X -> Y and X -> M -> Y carry the effect; Z's are grey
#' plot_dag_effect(dag, effect = 1.5)
#'
#' # Two effects on one scale, with patchwork
#' if (requireNamespace("patchwork", quietly = TRUE)) {
#'   library(patchwork)
#'   plot_dag_effect(dag, 1.5, edge_max = 2) + ggplot2::labs(title = "True effect") +
#'     plot_dag_effect(dag, -0.5, edge_max = 2) + ggplot2::labs(title = "Estimate") +
#'     plot_layout(ncol = 1)
#' }
#'
#' @seealso [plot_dag_custom()], whose `edge_values` argument this uses.
#' @export
plot_dag_effect <- function(dag, effect, exposure = NULL, outcome = NULL,
                            edge_max = NULL, ...) {
  dag <- as_dagitty(dag)
  if (!is.numeric(effect) || length(effect) != 1 || !is.finite(effect)) {
    stop("`effect` must be a single finite number.", call. = FALSE)
  }
  exposure <- resolve_role(dag, exposure, dagitty::exposures, "exposure")
  outcome  <- resolve_role(dag, outcome, dagitty::outcomes, "outcome")
  if (is.null(edge_max)) edge_max <- abs(effect)

  edges <- causal_path_edges(dag, exposure, outcome)
  plot_dag_custom(dag, edge_values = stats::setNames(rep(effect, length(edges)), edges),
                  edge_max = edge_max, ...)
}

# The single exposure or outcome: given, or read from the DAG.
resolve_role <- function(dag, value, getter, role) {
  if (is.null(value)) value <- getter(dag)
  if (!is.character(value) || length(value) != 1) {
    stop("Give one `", role, "`, or mark one variable as [", role,
         "] in the DAG.", call. = FALSE)
  }
  if (!value %in% names(dag)) {
    stop("`", role, "` \"", value, "\" is not a variable in the DAG.",
         call. = FALSE)
  }
  value
}

# Edges ("<parent> -> <child>") on every directed path from `from` to `to`.
causal_path_edges <- function(dag, from, to) {
  paths <- as.character(unlist(dagitty::paths(dag, from, to, directed = TRUE)$paths))
  steps <- strsplit(paths, " -> ", fixed = TRUE)
  edges <- unlist(lapply(steps, function(s) {
    if (length(s) < 2) return(character(0))
    paste(s[-length(s)], "->", s[-1])
  }))
  unique(as.character(edges))
}
