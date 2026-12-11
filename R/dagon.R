# ==============================================================================
# Causal DAG Visualization and Simulation
# Based on dagitty, ggdag, and "The Data Analyst's Guide to Cause and Effect"
# ==============================================================================


# ------------------------------------------------------------------------------
# Internal helper: coerce input to a dagitty object
# ------------------------------------------------------------------------------
as_dagitty <- function(dag) {
  if (inherits(dag, "dagitty")) {
    return(dag)
  }
  if (is.character(dag) && length(dag) == 1) {
    return(dagitty::dagitty(dag))
  }
  stop("`dag` must be a `dagitty` object or a single character string ",
       "specifying a DAG.", call. = FALSE)
}


# ------------------------------------------------------------------------------
# Internal helper: shared setup for the effect-estimation script generators
# ------------------------------------------------------------------------------
# Validates arguments, resolves the exposure and outcome, and finds a minimal
# adjustment set. Returns the resolved names, the adjustment variables, and
# header comment lines for the generated script.
prepare_estimation <- function(dag, exposure, outcome, outcome_column,
                               is_binary_outcome, outcome_type,
                               include_bootstrap, n_bootstrap, set_label) {

  dag <- as_dagitty(dag)

  is_flag <- function(x) is.logical(x) && length(x) == 1 && !is.na(x)
  is_name <- function(x) is.character(x) && length(x) == 1 && !is.na(x) && nzchar(x)

  if (!is_flag(is_binary_outcome)) {
    stop("`is_binary_outcome` must be TRUE or FALSE.", call. = FALSE)
  }
  # `is_binary_outcome = TRUE` is the older way to say `outcome_type = "binary"`
  if (is.null(outcome_type)) {
    outcome_type <- if (is_binary_outcome) "binary" else "continuous"
  }
  outcome_types <- c("continuous", "binary", "poisson")
  if (!is_name(outcome_type) || !outcome_type %in% outcome_types) {
    stop("`outcome_type` must be \"continuous\", \"binary\" or \"poisson\".",
         call. = FALSE)
  }
  if (is_binary_outcome && outcome_type != "binary") {
    stop("`is_binary_outcome = TRUE` conflicts with `outcome_type = \"",
         outcome_type, "\"`. Use `outcome_type` alone.", call. = FALSE)
  }
  if (!is_flag(include_bootstrap)) {
    stop("`include_bootstrap` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.numeric(n_bootstrap) || length(n_bootstrap) != 1 || is.na(n_bootstrap) ||
      n_bootstrap < 1 || n_bootstrap %% 1 != 0) {
    stop("`n_bootstrap` must be a single positive whole number.", call. = FALSE)
  }

  # Determine exposure and outcome
  if (is.null(exposure)) exposure <- dagitty::exposures(dag)[1]
  if (is.null(outcome))  outcome  <- dagitty::outcomes(dag)[1]

  if (!is_name(exposure)) {
    stop("Please specify `exposure` or declare it in the DAG.", call. = FALSE)
  }
  if (!is_name(outcome)) {
    stop("Please specify `outcome` or declare it in the DAG.", call. = FALSE)
  }
  missing_vars <- setdiff(c(exposure, outcome), names(dag))
  if (length(missing_vars) > 0) {
    stop("Not found in DAG: ", paste(missing_vars, collapse = ", "), call. = FALSE)
  }
  if (is.null(outcome_column)) outcome_column <- outcome
  if (!is_name(outcome_column)) {
    stop("`outcome_column` must be a single character string.", call. = FALSE)
  }

  # Get minimal adjustment sets from dagitty
  adj_sets <- dagitty::adjustmentSets(dag, exposure = exposure,
                                      outcome = outcome, type = "minimal")
  adj_sets <- lapply(adj_sets, function(s) as.character(unlist(s)))
  identifiable <- length(adj_sets) > 0
  adj_vars <- if (identifiable) adj_sets[[1]] else character(0)

  if (!identifiable) {
    warning("No valid adjustment set exists for the effect of ", exposure,
            " on ", outcome, " in this DAG; the generated script does not ",
            "adjust for confounding, so its estimate is biased.", call. = FALSE)
  }

  adj_text <- if (!identifiable) {
    "(None valid: the effect is not identifiable by adjustment; estimate is confounded)"
  } else if (length(adj_vars) > 0) {
    paste(adj_vars, collapse = ", ")
  } else {
    "(None needed)"
  }

  header <- c(
    sprintf("# Focal Exposure: %s | Focal Outcome: %s", exposure, outcome),
    sprintf("# %s: %s", set_label, adj_text)
  )
  if (length(adj_sets) > 1) {
    alt <- vapply(adj_sets[-1], function(s) {
      if (length(s) > 0) paste(s, collapse = ", ") else "(empty set)"
    }, character(1))
    header <- c(header, sprintf("# Alternative %s: %s", set_label, alt))
  }

  list(exposure = exposure, outcome = outcome, outcome_column = outcome_column,
       outcome_type = outcome_type, adj_vars = adj_vars, header = header)
}


# ------------------------------------------------------------------------------
# Function 1: Plot a DAG with plain observed letters and circled unobserved nodes
# ------------------------------------------------------------------------------
#' Plot DAG with Observed Letters and Circled Latent Nodes
#'
#' Draws a causal directed acyclic graph (DAG) in the style of
#' "The Data Analyst's Guide to Cause and Effect": observed variables are shown
#' as plain bold letters, and unobserved (latent) variables are shown as bold
#' letters enclosed in an open circle. Axes, grid lines, and other chart
#' decoration are removed, leaving a blank white background.
#'
#' @param dag An object of class `dagitty`, or a character string specifying a
#'   DAG in dagitty syntax (e.g. `"dag { X -> Y }"`). Latent variables are
#'   declared with the `[latent]` attribute (e.g. `"dag { U [latent]; U -> X }"`).
#' @param layout Character string specifying the layout algorithm passed to
#'   [ggdag::tidy_dagitty()] (e.g. `"auto"`, `"circle"`, `"sugiyama"`). If the
#'   DAG already has coordinates, they are used.
#' @param node_size Numeric. The smallest size of the circle drawn for
#'   unobserved (latent) nodes. A circle grows to fit a wider label, such as
#'   one with several subscripts, up to twice this size; a label too wide
#'   even for that is drawn smaller to fit.
#' @param text_size Numeric. Font size for node labels.
#' @param node_labels How to label the nodes:
#'   * `TRUE` (the default): node names are formatted with
#'     [format_node_label()], so underscores become subscripts
#'     (`M_p_t` is drawn as \eqn{M_{p,t}}), a trailing `p1` or `m1` in a
#'     subscript becomes `+1` or `-1` (`M_p_tp1` is drawn as
#'     \eqn{M_{p,t+1}}), and Greek letter names are drawn as Greek letters
#'     (`mu_p_t` is drawn as \eqn{\mu_{p,t}}). Labels set with the `labels`
#'     argument of [ggdag::dagify()] are used instead for the nodes they
#'     name, read as plotmath.
#'   * `FALSE`: node names are drawn as they are written.
#'   * A named character vector of [plotmath][grDevices::plotmath]
#'     expressions, such as `c(M_p_t = "M[p*','*t]", Y = "bar(Y)")`, for
#'     the nodes it names; other nodes are formatted as with `TRUE`.
#'
#'   A label that is not a valid plotmath expression is drawn as plain text.
#' @param edge_values Optional named numeric vector of values for some
#'   edges, such as effects or path coefficients. Names are paths
#'   (`"X -> Y"`) or coefficient names (`b_X_Y`), as in the `coefficients`
#'   argument of [dag_to_sim_script()]. Each named edge is drawn blue if its
#'   value is positive and red if it is negative, with a width that grows
#'   with the size of the value; the other edges are drawn thin and grey. With
#'   the default `NULL`, all edges are drawn black. [plot_dag_effect()] uses
#'   this to draw an effect on the causal paths from an exposure to an
#'   outcome.
#' @param edge_max The size of value drawn with the widest edge. Defaults to
#'   the largest absolute value in `edge_values`. Give the same `edge_max` to
#'   several plots to draw their edges on the same scale.
#' @param expand Space added around the nodes, as a fraction of the range of
#'   the node positions, so that labels at the edges are not cut off: one
#'   number for both axes, or `c(x, y)`. Passed to [ggdag::expand_plot()].
#'   Defaults to 0.1 (10% on each side).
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
#' @return A `ggplot` object displaying the DAG on a blank white background.
#'
#' @examples
#' # 1. Define DAG with dagitty syntax (declaring U as unobserved/latent)
#' dag_example <- dagitty::dagitty("dag {
#'   U [latent]
#'   X [exposure]
#'   Y [outcome]
#'
#'   U -> X
#'   U -> Y
#'   X -> Y
#' }")
#'
#' # 2. Plot the DAG:
#' # - Blank white background
#' # - X and Y shown as plain letters
#' # - U shown as a circled letter
#' p <- plot_dag_custom(dag_example)
#' print(p)
#'
#' # A DAG can also be supplied as a string
#' plot_dag_custom("dag { A -> B -> C; A -> C }", layout = "circle")
#'
#' # --- More example DAGs ---
#' mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
#' mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
#' collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
#' m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
#'                         U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"
#'
#' # Single mediator: X affects Y directly and through M
#' plot_dag_custom(mediator_dag)
#'
#' # Multiple mediators: X affects Y through M1, through M2, and directly
#' plot_dag_custom(mediators_dag)
#'
#' # Collider: C is caused by both X and Y
#' plot_dag_custom(collider_dag)
#'
#' # M-bias: M is a collider between unobserved causes of X (U1) and of Y (U2),
#' # which are drawn as circled letters
#' plot_dag_custom(m_bias_dag)
#'
#' # Subscripts, time offsets and Greek letters in node names
#' panel_dag <- dagitty::dagitty('dag {
#'   X_p_t [exposure, pos="0,0"]
#'   mu_p [latent, pos="1,1"]
#'   M_p_tp1 [pos="1,0"]
#'   Y_p_tp2 [outcome, pos="2,0"]
#'   X_p_t -> M_p_tp1 -> Y_p_tp2
#'   mu_p -> X_p_t
#'   mu_p -> Y_p_tp2
#' }')
#' plot_dag_custom(panel_dag)
#'
#' # Custom plotmath labels for some nodes
#' plot_dag_custom(panel_dag, node_labels = c(mu_p = "bar(mu)[p]"))
#'
#' # Node names exactly as written
#' plot_dag_custom(panel_dag, node_labels = FALSE)
#'
#' # Edges coloured and sized by path coefficients
#' plot_dag_custom(mediator_dag,
#'                 edge_values = c("X -> M" = 0.5, "M -> Y" = 2, "X -> Y" = -1))
#'
#' @importFrom ggplot2 ggplot aes geom_point geom_text geom_label unit theme
#'   element_rect .data
#' @export
plot_dag_custom <- function(dag,
                            layout = "auto",
                            node_size = 9,
                            text_size = 4.5,
                            node_labels = TRUE,
                            edge_values = NULL,
                            edge_max = NULL,
                            expand = 0.1) {

  # Ensure the input is a valid dagitty object (keeping any dagify labels)
  dagify_labels <- if (inherits(dag, "dagitty")) attr(dag, "labels") else NULL
  dag <- as_dagitty(dag)

  # Identify latent (unobserved) variables from dagitty
  latent_vars <- dagitty::latents(dag)

  # Convert dagitty object into a tidy_dagitty data structure
  td <- ggdag::tidy_dagitty(dag, layout = layout)
  td_data <- as.data.frame(td$data)
  edge_style <- resolve_edge_style(dag, td_data, edge_values, edge_max)

  # Extract distinct node coordinates and annotate latent status
  node_df <- unique(td_data[!is.na(td_data$name), c("name", "x", "y")])
  node_df$is_latent <- node_df$name %in% latent_vars
  node_df$label <- resolve_node_labels(node_df$name, node_labels, dagify_labels)

  # Separate observed and unobserved (latent) subsets
  observed_nodes <- node_df[!node_df$is_latent, , drop = FALSE]
  latent_nodes   <- node_df[node_df$is_latent, , drop = FALSE]

  # Grow each latent circle (or, past a limit, shrink its text) to fit its label
  fit <- fit_latent_circles(latent_nodes$label, node_size, text_size)
  latent_nodes$circle_size <- fit$circle_size
  latent_nodes$text_size   <- fit$text_size

  if (!is.numeric(expand) || !length(expand) %in% 1:2 || any(!is.finite(expand)) ||
      any(expand < 0)) {
    stop("`expand` must be one or two non-negative numbers.", call. = FALSE)
  }
  expand <- rep_len(expand, 2)

  # Build ggplot DAG
  p <- ggplot(td_data, aes(x = .data$x, y = .data$y,
                           xend = .data$xend, yend = .data$yend)) +
    # Draw directed causal edges with arrows
    edge_style$layers +

    # Unobserved / latent nodes: Draw an open circle border with a white fill
    geom_point(
      data = latent_nodes,
      aes(x = .data$x, y = .data$y, size = .data$circle_size),
      shape = 21,
      fill = "white",
      color = "black",
      stroke = 1,
      inherit.aes = FALSE
    ) +
    # Unobserved / latent nodes: Place letter inside the circle
    geom_text(
      data = latent_nodes,
      aes(x = .data$x, y = .data$y, label = .data$label, size = .data$text_size),
      color = "black",
      fontface = "bold",
      parse = TRUE,
      inherit.aes = FALSE
    ) +
    # Circle and latent text sizes are set above, in ggplot2 size units
    ggplot2::scale_size_identity() +

    # Observed nodes: Plain letters on white background (no enclosing circle)
    # geom_label with linewidth = 0 hides the box border while masking edges
    geom_label(
      data = observed_nodes,
      aes(x = .data$x, y = .data$y, label = .data$label),
      fill = "white",
      color = "black",
      linewidth = 0,
      label.padding = unit(0.2, "lines"),
      size = text_size,
      fontface = "bold",
      parse = TRUE,
      inherit.aes = FALSE
    ) +

    # Room around the nodes so labels at the plot edges are not cut off
    ggdag::expand_plot(expand_x = ggplot2::expansion(mult = expand[1]),
                       expand_y = ggplot2::expansion(mult = expand[2])) +
    # Draw labels and circles in full even if they reach past the panel
    ggplot2::coord_cartesian(clip = "off") +

    # Strip axes, ticks, grid lines, and set pure blank white background
    ggdag::theme_dag() +
    theme(
      panel.background = element_rect(fill = "white", color = NA),
      plot.background  = element_rect(fill = "white", color = NA)
    )

  p
}

# Plotmath labels for plot_dag_custom(): formatted names, overridden by labels
# from dagify() and then by user-supplied labels; invalid ones become text.
resolve_node_labels <- function(names, node_labels, dagify_labels = NULL) {
  # plotmath ignores fontface, so bold is set in the expression itself
  if (isFALSE(node_labels)) return(paste0("bold(", plotmath_text_vec(names), ")"))

  custom <- NULL
  if (is.character(node_labels)) {
    if (is.null(names(node_labels)) || any(names(node_labels) == "")) {
      stop("`node_labels` must be TRUE, FALSE or a named character vector.",
           call. = FALSE)
    }
    unknown <- setdiff(names(node_labels), names)
    if (length(unknown) > 0) {
      stop("`node_labels` names nodes that are not in the DAG: ",
           paste(unknown, collapse = ", "), ".", call. = FALSE)
    }
    custom <- node_labels
  } else if (!isTRUE(node_labels)) {
    stop("`node_labels` must be TRUE, FALSE or a named character vector.",
         call. = FALSE)
  }

  labels <- format_node_label(names)
  for (given in list(dagify_labels, custom)) {
    if (is.null(given) || is.null(names(given))) next
    hit <- match(names(given), names)
    keep <- !is.na(hit)
    labels[hit[keep]] <- as.character(given[keep])
  }
  bad <- !vapply(labels, is_single_expression, logical(1))
  labels[bad] <- plotmath_text_vec(labels[bad])
  paste0("bold(", labels, ")")
}

# Circle and text sizes (ggplot2 size units) for latent nodes, so each circle
# holds its plotmath label. A circle's diameter is about 0.75 * size mm (shape
# 21). It grows from node_size to fit the label's diagonal, up to twice
# node_size; a label too big even then is drawn smaller.
fit_latent_circles <- function(labels, node_size, text_size) {
  n <- length(labels)
  out <- list(circle_size = rep(node_size, n), text_size = rep(text_size, n))
  if (n == 0) return(out)

  extent <- plotmath_extent_mm(labels, text_size)
  needed <- sqrt(extent$width^2 + extent$height^2) + 1  # diagonal plus 1 mm
  min_d  <- 0.75 * node_size
  max_d  <- 2 * min_d

  out$circle_size <- pmin(pmax(min_d, needed), max_d) / 0.75
  out$text_size   <- text_size * pmin(1, max_d / needed)
  out
}

# Width and height in mm of plotmath labels drawn in bold at `text_size`
# (ggplot2 size units), measured on a temporary null device.
plotmath_extent_mm <- function(labels, text_size) {
  old <- grDevices::dev.cur()
  grDevices::pdf(NULL)
  on.exit({
    grDevices::dev.off()
    if (old > 1) grDevices::dev.set(old)
  }, add = TRUE)

  gp <- grid::gpar(fontsize = text_size * ggplot2::.pt, fontface = "bold")
  measure <- function(label) {
    expr <- tryCatch(parse(text = label, keep.source = FALSE),
                     error = function(e) label)
    g <- grid::textGrob(expr, gp = gp)
    c(grid::convertWidth(grid::grobWidth(g), "mm", valueOnly = TRUE),
      grid::convertHeight(grid::grobHeight(g), "mm", valueOnly = TRUE))
  }
  m <- vapply(labels, measure, numeric(2), USE.NAMES = FALSE)
  list(width = m[1, ], height = m[2, ])
}

plotmath_text_vec <- function(x) {
  vapply(x, plotmath_text, character(1), USE.NAMES = FALSE)
}

# Edge colours and widths for plot_dag_custom(): without edge_values, the
# default black edges; with them, named edges blue (positive) or red
# (negative) with widths scaled by size, and other edges thin and grey.
resolve_edge_style <- function(dag, td_data, edge_values, edge_max) {
  if (is.null(edge_values)) return(list(layers = list(ggdag::geom_dag_edges())))

  values <- match_edge_values(dag, edge_values)
  if (is.null(edge_max)) {
    edge_max <- if (length(values) > 0) max(abs(values)) else 0
  }
  if (!is.numeric(edge_max) || length(edge_max) != 1 || !is.finite(edge_max) ||
      edge_max < 0) {
    stop("`edge_max` must be a single non-negative number.", call. = FALSE)
  }

  key <- paste0(td_data$name, "->", td_data$to)
  value <- unname(values[key])
  has_value <- !is.na(value)
  size <- if (edge_max > 0) pmin(abs(value) / edge_max, 1) else 0

  td_data$edge_colour <- ifelse(!has_value, "grey70",
                         ifelse(value > 0, "#2166AC",
                         ifelse(value < 0, "#B2182B", "grey40")))
  td_data$edge_width <- ifelse(has_value, 0.6 + 2.9 * size, 0.4)

  list(layers = list(
    ggdag::geom_dag_edges(
      aes(edge_colour = .data$edge_colour, edge_width = .data$edge_width),
      data_directed = td_data[!is.na(td_data$direction) &
                                td_data$direction == "->", , drop = FALSE],
      data_bidirected = td_data[!is.na(td_data$direction) &
                                  td_data$direction == "<->", , drop = FALSE]
    ),
    ggraph::scale_edge_colour_identity(),
    ggraph::scale_edge_width_identity()
  ))
}

# Match a named numeric vector to the DAG's directed edges. Names are
# "<parent> -> <child>" or "b_<parent>_<child>"; returns values named
# "<parent>-><child>".
match_edge_values <- function(dag, edge_values) {
  if (!is.numeric(edge_values) || any(!is.finite(edge_values))) {
    stop("`edge_values` must be a named numeric vector of finite values.",
         call. = FALSE)
  }
  given <- names(edge_values)
  if (length(edge_values) > 0 &&
      (is.null(given) || anyNA(given) || any(!nzchar(given)))) {
    stop("Every element of `edge_values` must be named, e.g. ",
         "`c(\"X -> Y\" = 0.5)` or `c(b_X_Y = 0.5)`.", call. = FALSE)
  }
  all_edges <- dagitty::edges(dag)
  directed  <- all_edges[all_edges$e == "->", , drop = FALSE]
  path_keys <- paste0(directed$v, "->", directed$w)
  b_names   <- paste0("b_", directed$v, "_", directed$w)

  key <- gsub("[[:space:]]", "", given)
  idx <- match(key, path_keys)
  idx[is.na(idx)] <- match(key[is.na(idx)], b_names)
  if (anyNA(idx)) {
    stop("`edge_values` names not matching a directed path in the DAG: ",
         paste(given[is.na(idx)], collapse = ", "), ".", call. = FALSE)
  }
  if (anyDuplicated(idx)) {
    stop("`edge_values` gives more than one value for: ",
         paste(unique(path_keys[idx][duplicated(idx)]), collapse = ", "), ".",
         call. = FALSE)
  }
  stats::setNames(as.numeric(edge_values), path_keys[idx])
}


# Match user-supplied path coefficients to the DAG's directed edges. Returns a
# named list with one value per edge, keyed by `b_<parent>_<child>`; edges not
# given in `coefficients` default to 1.
resolve_path_coefficients <- function(dag, coefficients) {
  all_edges <- dagitty::edges(dag)
  directed  <- all_edges[all_edges$e == "->", , drop = FALSE]
  from <- as.character(directed$v)
  to   <- as.character(directed$w)
  b_names <- paste0("b_", from, "_", to)
  values  <- stats::setNames(as.list(rep(1, length(b_names))), b_names)

  if (is.null(coefficients) || length(coefficients) == 0) return(values)

  if (!(is.list(coefficients) || is.numeric(coefficients))) {
    stop("`coefficients` must be a named list or named numeric vector.",
         call. = FALSE)
  }
  given <- names(coefficients)
  if (is.null(given) || anyNA(given) || any(!nzchar(given))) {
    stop("Every element of `coefficients` must be named, e.g. ",
         "`list(b_X_Y = 0.5)` or `list(\"X -> Y\" = 0.5)`.", call. = FALSE)
  }

  # Accept "b_<parent>_<child>" or "<parent> -> <child>" (spaces optional)
  path_keys <- paste0(from, "->", to)
  key <- gsub("[[:space:]]", "", given)
  idx <- match(key, b_names)
  by_path <- is.na(idx)
  idx[by_path] <- match(key[by_path], path_keys)

  unknown <- given[is.na(idx)]
  if (length(unknown) > 0) {
    stop("`coefficients` names not matching a directed path in the DAG: ",
         paste(unknown, collapse = ", "), ". Paths in the DAG: ",
         paste(b_names, collapse = ", "), ".", call. = FALSE)
  }
  dup <- b_names[idx][duplicated(idx)]
  if (length(dup) > 0) {
    stop("`coefficients` gives more than one value for: ",
         paste(unique(dup), collapse = ", "), ".", call. = FALSE)
  }

  for (i in seq_along(idx)) {
    value <- coefficients[[i]]
    if (!is.numeric(value) || length(value) != 1 || !is.finite(value)) {
      stop("`coefficients` value for ", given[i],
           " must be a single finite number.", call. = FALSE)
    }
    values[[b_names[idx[i]]]] <- as.numeric(value)
  }
  values
}

# Write a coefficient as R code: whole numbers keep one decimal place ("1.0"),
# others are written in full ("0.25", "-1.5", "1e-04").
format_coefficient <- function(x) {
  if (x %% 1 == 0 && abs(x) < 1e15) sprintf("%.1f", x) else format(x, digits = 15)
}


# ------------------------------------------------------------------------------
# Function 2: Generate an R script to simulate data from the DAG
# ------------------------------------------------------------------------------
#' Generate Simulation Script Text from a DAG
#'
#' Writes an executable R script that simulates synthetic data consistent with
#' a causal DAG. Follows the conventions in "The Data Analyst's Guide to Cause
#' and Effect" (Bendixen & Purzycki, 2026;
#' <https://theissbendixen.com/dag-book/>), in the style of the simulations in
#' McElreath's 'rethinking' package
#' (<https://github.com/rmcelreath/rethinking>): variables are simulated in
#' topological order, each causal path gets a named coefficient
#' (`b_<parent>_<child>`), continuous variables receive additive Gaussian
#' noise, binary variables are drawn with [stats::rbinom()] using
#' [stats::plogis()] as the inverse link, and counts are drawn with
#' [stats::rpois()] using [exp()] as the inverse link.
#'
#' @section Count (Poisson) variables:
#' A variable's parents act on a count through its log mean, so their effects
#' multiply: with a path coefficient of 1 (the default), a one-unit increase
#' in a parent multiplies the mean count by `exp(1)`, about 2.7. Coefficients
#' of 0.5 or less usually give more realistic counts. A count that affects
#' another count can make it extremely large, so a warning is given when that
#' effect, directly and through continuous variables, is above 0.25 (the sum
#' over those paths of the product of their coefficients); set smaller ones
#' with `coefficients`.
#'
#' Outcomes are taken from variables marked `[outcome]` in the DAG; if none are
#' marked, sink nodes (nodes with no outgoing directed edges) are treated as
#' outcomes.
#'
#' @param dag A `dagitty` object, or a character string specifying a DAG in
#'   dagitty syntax.
#' @param n Sample size to include in the generated script (default: 1e4).
#' @param seed Random seed to set in the generated script (default: 16).
#' @param binary_nodes Character vector of variable names to treat as binary.
#' @param outcome_type One of `"both"`, `"continuous"`, `"binary"`, or
#'   `"poisson"` (a count). Controls how designated outcomes are simulated.
#'   With `"both"`, each outcome `Y` is written twice: as `Y_cont`
#'   (continuous) and `Y_bin` (binary); if `Y` has descendants in the DAG,
#'   they are simulated from `Y_cont`.
#' @param coefficients Optional named list (or named numeric vector) of path
#'   coefficients. Each name is either the coefficient's name in the script,
#'   `b_<parent>_<child>` (e.g. `b_X_Y`), or the path itself,
#'   `"<parent> -> <child>"` (e.g. `"X -> Y"`); each value is a single finite
#'   number. Paths not listed keep the default coefficient of 1. A name that
#'   does not match a directed path in the DAG is an error.
#' @param poisson_nodes Character vector of variable names to treat as counts,
#'   drawn from a Poisson distribution. An outcome listed here is a count
#'   even with `outcome_type = "both"` or `"continuous"`. A variable cannot be
#'   in both `binary_nodes` and `poisson_nodes`.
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
#' @return A single character string containing the executable R simulation
#'   script. Use [cat()] to print it, [writeLines()] to save it, or
#'   `eval(parse(text = ...))` to run it; running it creates a data frame `d`.
#'
#' @examples
#' # 1. Define DAG with dagitty syntax (declaring U as unobserved/latent)
#' dag_example <- dagitty::dagitty("dag {
#'   U [latent]
#'   X [exposure]
#'   Y [outcome]
#'
#'   U -> X
#'   U -> Y
#'   X -> Y
#' }")
#'
#' # 2. Generate a simulation script
#' sim_code <- dag_to_sim_script(
#'   dag = dag_example,
#'   n = 10000,
#'   seed = 16,
#'   outcome_type = "both"
#' )
#'
#' # Print the generated R script text to console
#' cat(sim_code)
#'
#' # Binary nodes and smaller samples
#' dag <- dagitty::dagitty("dag { Z -> X -> Y; Z -> Y }")
#' script <- dag_to_sim_script(dag, n = 500, binary_nodes = "Z")
#' cat(script)
#'
#' # Run the generated script in a fresh environment
#' env <- new.env()
#' eval(parse(text = script), envir = env)
#' head(env$d)
#'
#' # --- More example DAGs ---
#' mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
#' mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
#' collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
#' m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
#'                         U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"
#'
#' # Single mediator: M is simulated after X and before Y
#' cat(dag_to_sim_script(mediator_dag, n = 1000, binary_nodes = "X"))
#'
#' # Multiple mediators: each path gets its own coefficient (b_X_M1, b_M1_Y, ...)
#' cat(dag_to_sim_script(mediators_dag, n = 1000))
#'
#' # Collider: C is simulated from X and Y; because Y has a descendant, C is
#' # simulated from the continuous formulation of Y
#' cat(dag_to_sim_script(collider_dag, n = 1000))
#'
#' # M-bias: the unobserved U1 and U2 are simulated too, then M from both
#' cat(dag_to_sim_script(m_bias_dag, n = 1000, outcome_type = "continuous"))
#'
#' # Set path coefficients with a named list; unlisted paths stay at 1.
#' # Names can be coefficient names (b_X_M) or paths ("M -> Y").
#' cat(dag_to_sim_script(mediator_dag, n = 1000,
#'                       coefficients = list(b_X_M = 0.5, "M -> Y" = 2,
#'                                           b_X_Y = -0.25)))
#'
#' # A count outcome and a count confounder, with smaller coefficients
#' cat(dag_to_sim_script("dag { X [exposure]; Y [outcome]; Z -> X; Z -> Y; X -> Y }",
#'                       n = 1000, binary_nodes = "X", poisson_nodes = "Z",
#'                       outcome_type = "poisson",
#'                       coefficients = list(b_X_Y = 0.5, b_Z_Y = 0.2, b_Z_X = 0.3)))
#'
#' @export
dag_to_sim_script <- function(dag,
                              n = 10000,
                              seed = 16,
                              binary_nodes = character(0),
                              outcome_type = c("both", "continuous", "binary",
                                               "poisson"),
                              coefficients = NULL,
                              poisson_nodes = character(0)) {

  dag <- as_dagitty(dag)
  outcome_type <- match.arg(outcome_type)
  coef_values <- resolve_path_coefficients(dag, coefficients)

  if (!is.numeric(n) || length(n) != 1 || is.na(n) || n < 1 || n %% 1 != 0) {
    stop("`n` must be a single positive whole number.", call. = FALSE)
  }
  if (!is.numeric(seed) || length(seed) != 1 || is.na(seed) || seed %% 1 != 0) {
    stop("`seed` must be a single whole number.", call. = FALSE)
  }
  if (!is.character(binary_nodes)) {
    stop("`binary_nodes` must be a character vector.", call. = FALSE)
  }
  if (!is.character(poisson_nodes)) {
    stop("`poisson_nodes` must be a character vector.", call. = FALSE)
  }
  in_both <- intersect(binary_nodes, poisson_nodes)
  if (length(in_both) > 0) {
    stop("In both `binary_nodes` and `poisson_nodes`: ",
         paste(in_both, collapse = ", "), ".", call. = FALSE)
  }
  unknown <- setdiff(binary_nodes, names(dag))
  if (length(unknown) > 0) {
    warning("`binary_nodes` not found in DAG: ",
            paste(unknown, collapse = ", "), call. = FALSE)
  }
  unknown <- setdiff(poisson_nodes, names(dag))
  if (length(unknown) > 0) {
    warning("`poisson_nodes` not found in DAG: ",
            paste(unknown, collapse = ", "), call. = FALSE)
  }

  # Topological sorting ensures variables are simulated after their causal parents
  topo_order <- unlist(dagitty::topologicalOrdering(dag))
  var_order  <- names(sort(topo_order))

  # Extract explicit outcomes if defined in DAG, otherwise sink nodes
  explicit_outcomes <- dagitty::outcomes(dag)
  if (length(explicit_outcomes) == 0) {
    # Default to nodes with no outgoing directed edges
    all_edges <- dagitty::edges(dag)
    directed  <- all_edges[all_edges$e == "->", , drop = FALSE]
    explicit_outcomes <- setdiff(var_order, as.character(directed$v))
  }

  # An outcome cannot be named as one discrete type and asked for as the other
  clash <- intersect(explicit_outcomes, switch(outcome_type,
                                               binary  = poisson_nodes,
                                               poisson = binary_nodes))
  if (length(clash) > 0) {
    stop("`outcome_type = \"", outcome_type, "\"` conflicts with `",
         if (outcome_type == "binary") "poisson_nodes" else "binary_nodes",
         "`, which lists the outcome ", paste(clash, collapse = ", "), ".",
         call. = FALSE)
  }
  count_nodes <- c(poisson_nodes, if (outcome_type == "poisson") explicit_outcomes)
  warn_count_chains(dag, count_nodes, binary_nodes, coef_values)

  # Build script lines
  n_text <- if (n >= 10000 && n %% 1000 == 0) {
    format(n, scientific = TRUE)
  } else {
    format(n, scientific = FALSE)
  }
  lines <- c(
    "# ==========================================================================",
    "# Synthetic Data Simulation from DAG",
    "# Conventions from 'The Data Analyst's Guide to Cause and Effect'",
    "# ==========================================================================",
    "",
    sprintf("set.seed(%s)", format(seed, scientific = FALSE)),
    sprintf("n <- %s", n_text),
    ""
  )

  # 1. Define causal path coefficients (b_<parent>_<child>)
  lines <- c(lines, "# --- 1. Path Coefficients ---")
  has_edges <- FALSE
  for (v in var_order) {
    parents_v <- dagitty::parents(dag, v)
    if (length(parents_v) > 0) {
      has_edges <- TRUE
      for (p in parents_v) {
        lines <- c(lines, sprintf("b_%s_%s <- %s", p, v,
                                  format_coefficient(coef_values[[paste0("b_", p, "_", v)]])))
      }
    }
  }
  if (!has_edges) lines <- c(lines, "# (No directed paths detected)")
  lines <- c(lines, "")

  # 2. Variable simulation in topological sequence
  lines <- c(lines, "# --- 2. Data Generation in Topological Order ---")
  df_cols <- character(0)

  for (v in var_order) {
    parents_v  <- dagitty::parents(dag, v)
    is_outcome <- v %in% explicit_outcomes
    is_binary  <- v %in% binary_nodes
    is_count   <- v %in% count_nodes

    if (length(parents_v) == 0) {
      # Exogenous variable
      if (is_binary) {
        lines <- c(lines, sprintf("# Exogenous binary variable: %s", v))
        lines <- c(lines, sprintf("%s <- rbinom(n, size = 1, prob = 0.5)", v))
      } else if (is_count) {
        lines <- c(lines, sprintf("# Exogenous count variable: %s", v))
        lines <- c(lines, sprintf("%s <- rpois(n, lambda = 1)", v))
      } else {
        lines <- c(lines, sprintf("# Exogenous continuous variable: %s", v))
        lines <- c(lines, sprintf("%s <- rnorm(n, mean = 0, sd = 1)", v))
      }
      df_cols <- c(df_cols, sprintf("%s = %s", v, v))

    } else {
      # Endogenous variable
      terms <- sprintf("%s * b_%s_%s", parents_v, parents_v, v)
      lin_pred <- paste(terms, collapse = " + ")

      if (is_count) {
        # Count outcome/mediator with a log link
        lines <- c(lines, sprintf("# Endogenous count variable: %s (Poisson, using exp)", v))
        lines <- c(lines, sprintf("%s <- rpois(n, lambda = exp(0.5 + %s))", v, lin_pred))
        df_cols <- c(df_cols, sprintf("%s = %s", v, v))

      } else if (is_outcome && outcome_type == "both") {
        # Provide both continuous and binary formulations
        lines <- c(lines, sprintf("# Outcome: %s (Continuous formulation)", v))
        lines <- c(lines, sprintf("%s_cont <- %s + rnorm(n, 0, 1)", v, lin_pred))
        lines <- c(lines, sprintf("# Outcome: %s (Binary formulation using plogis)", v))
        lines <- c(lines, sprintf("%s_bin  <- rbinom(n, size = 1, prob = plogis(0.5 + %s))",
                                  v, lin_pred))
        # If the outcome has descendants, they are simulated from the
        # continuous formulation
        if (length(dagitty::children(dag, v)) > 0) {
          lines <- c(lines,
                     sprintf("# %s has descendants: they use the continuous formulation", v),
                     sprintf("%s <- %s_cont", v, v))
        }

        df_cols <- c(df_cols,
                     sprintf("%s_cont = %s_cont", v, v),
                     sprintf("%s_bin = %s_bin", v, v))

      } else if (is_binary || (is_outcome && outcome_type == "binary")) {
        # Binary outcome/mediator with inverse logit (plogis)
        lines <- c(lines, sprintf("# Endogenous binary variable: %s (using plogis)", v))
        lines <- c(lines, sprintf("%s <- rbinom(n, size = 1, prob = plogis(0.5 + %s))",
                                  v, lin_pred))
        df_cols <- c(df_cols, sprintf("%s = %s", v, v))

      } else {
        # Continuous variable with additive Gaussian disturbance
        lines <- c(lines, sprintf("# Endogenous continuous variable: %s", v))
        lines <- c(lines, sprintf("%s <- %s + rnorm(n, 0, 1)", v, lin_pred))
        df_cols <- c(df_cols, sprintf("%s = %s", v, v))
      }
    }
    lines <- c(lines, "")
  }

  # 3. Assemble into tidy data frame
  lines <- c(
    lines,
    "# --- 3. Assemble Data Frame ---",
    "d <- data.frame(",
    paste(paste0("  ", df_cols), collapse = ",\n"),
    ")",
    "",
    "# Preview simulated data",
    "head(d)"
  )

  paste(lines, collapse = "\n")
}

# Warn when one count affects another strongly enough to make it explode (its
# mean is exp(0.5 + effect * count + ...)). The effect on the log mean is
# followed along direct edges and through continuous variables, whose effects
# are linear; it stops at binary variables, which are bounded, and at other
# counts, which are checked as causes themselves.
warn_count_chains <- function(dag, count_nodes, binary_nodes, coef_values,
                              threshold = 0.25) {
  var_order <- names(sort(unlist(dagitty::topologicalOrdering(dag))))
  large <- character(0)
  for (cause in intersect(var_order, count_nodes)) {
    effect <- stats::setNames(as.numeric(var_order == cause), var_order)
    for (v in setdiff(var_order, cause)) {
      for (p in dagitty::parents(dag, v)) {
        effect[[v]] <- effect[[v]] + effect[[p]] * coef_values[[paste0("b_", p, "_", v)]]
      }
      if (v %in% count_nodes) {
        if (effect[[v]] > threshold) large <- c(large, paste(cause, "on", v))
        effect[[v]] <- 0
      }
      if (v %in% binary_nodes) effect[[v]] <- 0
    }
  }
  if (length(large) > 0) {
    warning("A count that affects another count can make it extremely large. ",
            "Consider smaller `coefficients`, so that the effect is ", threshold,
            " or less, for: ", paste(large, collapse = ", "), ".", call. = FALSE)
  }
  invisible(NULL)
}


# ------------------------------------------------------------------------------
# Function 3: Generate an R script to estimate a causal effect by G-computation
# ------------------------------------------------------------------------------
#' Generate G-Computation Estimation Script from a DAG
#'
#' Writes an executable R script that estimates the marginal average treatment
#' effect (ATE) of an exposure on an outcome by G-computation, following
#' Section 3.2 of "The Data Analyst's Guide to Cause and Effect" (Bendixen &
#' Purzycki, 2026; <https://theissbendixen.com/dag-book/>).
#'
#' The script fits an outcome model on the exposure plus a minimal adjustment
#' set found by [dagitty::adjustmentSets()], predicts each unit's potential
#' outcomes with the exposure set to 1 and to 0, and averages the difference.
#' With `include_bootstrap = TRUE`, it also computes a non-parametric bootstrap
#' confidence interval with [boot::boot()] and [boot::boot.ci()] (Section
#' 3.2.1).
#'
#' The generated script expects a data frame named `d` holding the exposure,
#' the outcome, and the adjustment variables, such as the one created by
#' running a script from [dag_to_sim_script()]. The contrast compares exposure
#' values of 1 and 0, which suits a binary exposure (for a continuous exposure
#' it is the effect of a one-unit change from 0).
#'
#' If several minimal adjustment sets exist, the first is used and the others
#' are listed in the script's header. If no valid adjustment set exists (for
#' example, when a latent variable confounds the exposure and outcome), a
#' warning is given and the script is written without adjustment, with a
#' header comment noting that its estimate is confounded.
#'
#' @param dag A `dagitty` object, or a character string specifying a DAG in
#'   dagitty syntax.
#' @param exposure Character string naming the exposure. If `NULL`, the first
#'   variable marked `[exposure]` in the DAG is used.
#' @param outcome Character string naming the outcome. If `NULL`, the first
#'   variable marked `[outcome]` in the DAG is used.
#' @param outcome_column Character string naming the outcome's column in `d`,
#'   if it differs from `outcome`. Use this with data from
#'   `dag_to_sim_script(outcome_type = "both")`, which names the outcome
#'   columns `<outcome>_cont` and `<outcome>_bin`. If `NULL` (the default),
#'   `outcome` is used.
#' @param is_binary_outcome Logical. If `TRUE`, the outcome model is a logistic
#'   regression (`glm()` with `family = binomial`) and predictions are on the
#'   probability scale, so the ATE is a risk difference. If `FALSE`, the
#'   outcome model is a linear regression (`lm()`), unless `outcome_type` says
#'   otherwise. The same as `outcome_type = "binary"`.
#' @param include_bootstrap Logical. If `TRUE`, the script also computes a
#'   bootstrapped confidence interval with the 'boot' package.
#' @param n_bootstrap Number of bootstrap replicates (default: 100, as in the
#'   book).
#' @param outcome_type One of `"continuous"`, `"binary"` or `"poisson"` (a
#'   count). With `"poisson"`, the outcome model is a Poisson regression
#'   (`glm()` with `family = poisson`) and predictions are mean counts, so the
#'   ATE is a difference in mean counts. If `NULL` (the default),
#'   `is_binary_outcome` decides between `"binary"` and `"continuous"`.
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
#' @return A single character string containing the executable R estimation
#'   script. Use [cat()] to print it, [writeLines()] to save it, or
#'   `eval(parse(text = ...))` to run it.
#'
#' @seealso [dag_to_sim_script()] to simulate data `d` from the same DAG.
#'
#' @examples
#' library(dagitty)
#'
#' # Define DAG
#' dag <- dagitty("dag {
#'   Z -> X
#'   Z -> Y
#'   X -> Y
#'   X [exposure]
#'   Y [outcome]
#' }")
#'
#' # 1. Emit G-computation code
#' cat(emit_gcomputation_script(dag, is_binary_outcome = FALSE))
#'
#' # 2. Emit IPW code (with stabilized weights)
#' cat(emit_ipw_script(dag, stabilized = TRUE, is_binary_outcome = FALSE))
#'
#' # Simulate data from the DAG, then estimate the effect of X on Y
#' # (the true effect is b_X_Y = 1)
#' gcomp_code <- emit_gcomputation_script(dag, include_bootstrap = FALSE)
#' env <- new.env()
#' sim_code <- dag_to_sim_script(dag, n = 1000, binary_nodes = "X",
#'                               outcome_type = "continuous")
#' eval(parse(text = sim_code), envir = env)
#' eval(parse(text = gcomp_code), envir = env)
#'
#' # Binary outcome with a bootstrapped confidence interval
#' cat(emit_gcomputation_script(dag, is_binary_outcome = TRUE))
#'
#' # Count outcome: the ATE is a difference in mean counts
#' cat(emit_gcomputation_script(dag, outcome_type = "poisson"))
#'
#' # --- More example DAGs ---
#' mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
#' mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
#' collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
#' m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
#'                         U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"
#'
#' # All path coefficients in simulated data are 1, so the true total effect of
#' # X on Y equals the number of directed paths from X to Y
#' estimate_gcomp <- function(dag) {
#'   env <- new.env()
#'   sim <- dag_to_sim_script(dag, n = 2000, binary_nodes = "X",
#'                            outcome_type = "continuous")
#'   eval(parse(text = sim), envir = env)
#'   eval(parse(text = emit_gcomputation_script(dag, include_bootstrap = FALSE)), envir = env)
#'   env$ate_point_estimate
#' }
#'
#' # Single mediator: no adjustment is needed for the total effect (true: 2);
#' # adjusting for M would remove the indirect path through M
#' cat(emit_gcomputation_script(mediator_dag, include_bootstrap = FALSE))
#' estimate_gcomp(mediator_dag)
#'
#' # Multiple mediators: total effect through M1, M2, and directly (true: 3)
#' estimate_gcomp(mediators_dag)
#'
#' # Collider: C is not adjusted for (true: 1)
#' estimate_gcomp(collider_dag)
#'
#' # M-bias: M is not in the adjustment set, because adjusting for it would open
#' # the path X <- U1 -> M <- U2 -> Y (true: 1)
#' estimate_gcomp(m_bias_dag)
#'
#' @export
emit_gcomputation_script <- function(dag,
                                     exposure = NULL,
                                     outcome = NULL,
                                     outcome_column = NULL,
                                     is_binary_outcome = FALSE,
                                     include_bootstrap = TRUE,
                                     n_bootstrap = 100,
                                     outcome_type = NULL) {

  setup <- prepare_estimation(dag, exposure, outcome, outcome_column,
                              is_binary_outcome, outcome_type,
                              include_bootstrap, n_bootstrap,
                              set_label = "Adjustment Set")
  exposure       <- setup$exposure
  outcome_column <- setup$outcome_column
  outcome_type   <- setup$outcome_type
  adj_vars       <- setup$adj_vars

  # Formulate regression formula
  rhs <- paste(c(exposure, adj_vars), collapse = " + ")
  formula_str <- sprintf("%s ~ %s", outcome_column, rhs)
  predict_type <- if (outcome_type == "continuous") "" else ', type = "response"'
  fit_model <- function(data_name) {
    if (outcome_type == "continuous") {
      sprintf("lm(%s, data = %s)", formula_str, data_name)
    } else {
      sprintf("glm(%s, data = %s, family = %s)", formula_str, data_name,
              if (outcome_type == "binary") "binomial" else "poisson")
    }
  }

  lines <- c(
    "# ==========================================================================",
    "# G-Computation Causal Effect Estimation",
    "# Conventions from Section 3.2 of 'The Data Analyst's Guide to Cause and Effect'",
    "# ==========================================================================",
    "",
    setup$header
  )

  # Section 3.2: Point estimate via potential outcomes
  lines <- c(
    lines,
    "",
    "# --- 1. Point Estimation via Potential Outcomes ---",
    sprintf("outcome_model <- %s", fit_model("d")),
    sprintf("d$EX1 <- predict(outcome_model, newdata = transform(d, %s = 1)%s)",
            exposure, predict_type),
    sprintf("d$EX0 <- predict(outcome_model, newdata = transform(d, %s = 0)%s)",
            exposure, predict_type),
    "ate_point_estimate <- with(d, mean(EX1) - mean(EX0))",
    "cat('Estimated Marginal ATE (G-computation):', ate_point_estimate, '\\n')",
    ""
  )

  # Section 3.2.1: Bootstrapped confidence interval
  if (include_bootstrap) {
    lines <- c(
      lines,
      "# --- 2. Bootstrapped Confidence Interval (Section 3.2.1) ---",
      "library(boot)",
      sprintf("n_bootstrap <- %s", format(n_bootstrap, scientific = FALSE)),
      "",
      "bootstrap_gcomp <- function(data, indices) {",
      "  d_boot <- data[indices, ]",
      sprintf("  model <- %s", fit_model("d_boot")),
      sprintf("  d_boot$EX1 <- predict(model, newdata = transform(d_boot, %s = 1)%s)",
              exposure, predict_type),
      sprintf("  d_boot$EX0 <- predict(model, newdata = transform(d_boot, %s = 0)%s)",
              exposure, predict_type),
      "  return(with(d_boot, mean(EX1) - mean(EX0)))",
      "}",
      "",
      "boot_res <- boot(data = d, statistic = bootstrap_gcomp, R = n_bootstrap)",
      "boot_ci_res <- boot.ci(boot_res, type = 'norm')",
      "print(boot_ci_res)"
    )
  }

  paste(lines, collapse = "\n")
}


# ------------------------------------------------------------------------------
# Function 4: Generate an R script to estimate a causal effect by IPW
# ------------------------------------------------------------------------------
#' Generate IPW Estimation Script from a DAG
#'
#' Writes an executable R script that estimates the marginal effect of a binary
#' exposure on an outcome by inverse probability weighting (IPW), following
#' Section 3.1 of "The Data Analyst's Guide to Cause and Effect" (Bendixen &
#' Purzycki, 2026; <https://theissbendixen.com/dag-book/>).
#'
#' The script fits a logistic treatment (propensity score) model of the
#' exposure on a minimal adjustment set found by [dagitty::adjustmentSets()],
#' turns the propensity scores into inverse probability weights, and fits a
#' weighted marginal structural model (MSM) of the outcome on the exposure
#' alone. The MSM's exposure coefficient is stored as `ipw_estimate`. With
#' `include_bootstrap = TRUE`, the script also computes a non-parametric
#' bootstrap confidence interval with [boot::boot()] and [boot::boot.ci()]
#' (Section 3.1.1), re-estimating the weights in each replicate. The standard
#' errors from `summary(msm_fit)` do not account for the estimated weights, so
#' the bootstrap interval is the one to report.
#'
#' The generated script expects a data frame named `d` holding the exposure
#' (coded 0/1), the outcome, and the adjustment variables, such as the one
#' created by running a script from [dag_to_sim_script()] with the exposure in
#' `binary_nodes`.
#'
#' If several minimal adjustment sets exist, the first is used and the others
#' are listed in the script's header. If no valid adjustment set exists (for
#' example, when a latent variable confounds the exposure and outcome), a
#' warning is given and the script is written without confounder adjustment,
#' with a header comment noting that its estimate is confounded.
#'
#' @inheritParams emit_gcomputation_script
#' @param exposure Character string naming the exposure, which must be binary
#'   (0/1). If `NULL`, the first variable marked `[exposure]` in the DAG is
#'   used.
#' @param stabilized Logical. If `TRUE` (the default), the script computes
#'   stabilized weights (`sw`), whose numerator is the marginal probability of
#'   the exposure received. If `FALSE`, it computes unstabilized weights (`w`).
#' @param is_binary_outcome Logical. If `TRUE`, the MSM is a weighted
#'   `glm()` with `family = quasibinomial`, so `ipw_estimate` is a marginal
#'   log odds ratio. If `FALSE`, the MSM is a weighted `lm()`, so `ipw_estimate`
#'   is the average treatment effect on the outcome's scale, unless
#'   `outcome_type` says otherwise. The same as `outcome_type = "binary"`.
#' @param outcome_type One of `"continuous"`, `"binary"` or `"poisson"` (a
#'   count). With `"poisson"`, the MSM is a weighted `glm()` with
#'   `family = quasipoisson`, so `ipw_estimate` is a marginal log rate ratio;
#'   the script also stores the difference in mean counts as
#'   `ipw_difference`. If `NULL` (the default), `is_binary_outcome` decides
#'   between `"binary"` and `"continuous"`.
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
#' @return A single character string containing the executable R estimation
#'   script. Use [cat()] to print it, [writeLines()] to save it, or
#'   `eval(parse(text = ...))` to run it.
#'
#' @seealso [dag_to_sim_script()] to simulate data `d` from the same DAG, and
#'   [emit_gcomputation_script()] for G-computation.
#'
#' @examples
#' library(dagitty)
#'
#' # Define DAG
#' dag <- dagitty("dag {
#'   Z -> X
#'   Z -> Y
#'   X -> Y
#'   X [exposure]
#'   Y [outcome]
#' }")
#'
#' # 1. Emit G-computation code
#' cat(emit_gcomputation_script(dag, is_binary_outcome = FALSE))
#'
#' # 2. Emit IPW code (with stabilized weights)
#' cat(emit_ipw_script(dag, stabilized = TRUE, is_binary_outcome = FALSE))
#'
#' # Simulate data with a binary exposure, then estimate the effect of X on Y
#' # (the true effect is b_X_Y = 1)
#' ipw_code <- emit_ipw_script(dag, include_bootstrap = FALSE)
#' env <- new.env()
#' sim_code <- dag_to_sim_script(dag, n = 1000, binary_nodes = "X",
#'                               outcome_type = "continuous")
#' eval(parse(text = sim_code), envir = env)
#' eval(parse(text = ipw_code), envir = env)
#' env$ipw_estimate
#'
#' # Unstabilized weights, binary outcome, bootstrapped confidence interval
#' cat(emit_ipw_script(dag, stabilized = FALSE, is_binary_outcome = TRUE))
#'
#' # Count outcome: a marginal log rate ratio and a difference in mean counts
#' cat(emit_ipw_script(dag, outcome_type = "poisson"))
#'
#' # --- More example DAGs ---
#' mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
#' mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
#' collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
#' m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
#'                         U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"
#'
#' # All path coefficients in simulated data are 1, so the true total effect of
#' # X on Y equals the number of directed paths from X to Y
#' estimate_ipw <- function(dag) {
#'   env <- new.env()
#'   sim <- dag_to_sim_script(dag, n = 2000, binary_nodes = "X",
#'                            outcome_type = "continuous")
#'   eval(parse(text = sim), envir = env)
#'   eval(parse(text = emit_ipw_script(dag, include_bootstrap = FALSE)), envir = env)
#'   env$ipw_estimate
#' }
#'
#' # Single mediator: the treatment model has no confounders to balance, so it is
#' # intercept-only and the weights are all 1 (true total effect: 2)
#' cat(emit_ipw_script(mediator_dag, include_bootstrap = FALSE))
#' estimate_ipw(mediator_dag)
#'
#' # Multiple mediators: mediators are not weighted on (true: 3)
#' estimate_ipw(mediators_dag)
#'
#' # Collider: C is not weighted on (true: 1)
#' estimate_ipw(collider_dag)
#'
#' # M-bias: M is not weighted on, because that would open the path
#' # X <- U1 -> M <- U2 -> Y (true: 1)
#' estimate_ipw(m_bias_dag)
#'
#' @export
emit_ipw_script <- function(dag,
                            exposure = NULL,
                            outcome = NULL,
                            outcome_column = NULL,
                            stabilized = TRUE,
                            is_binary_outcome = FALSE,
                            include_bootstrap = TRUE,
                            n_bootstrap = 100,
                            outcome_type = NULL) {

  if (!is.logical(stabilized) || length(stabilized) != 1 || is.na(stabilized)) {
    stop("`stabilized` must be TRUE or FALSE.", call. = FALSE)
  }

  setup <- prepare_estimation(dag, exposure, outcome, outcome_column,
                              is_binary_outcome, outcome_type,
                              include_bootstrap, n_bootstrap,
                              set_label = "Confounders to Balance")
  exposure       <- setup$exposure
  outcome_column <- setup$outcome_column
  outcome_type   <- setup$outcome_type
  adj_vars       <- setup$adj_vars

  treatment_rhs <- if (length(adj_vars) > 0) paste(adj_vars, collapse = " + ") else "1"
  treat_formula <- sprintf("%s ~ %s", exposure, treatment_rhs)
  msm_formula   <- sprintf("%s ~ %s", outcome_column, exposure)
  weight_var    <- if (stabilized) "sw" else "w"

  # Lines computing weights in data frame `data_name`, stored in `weight_name`
  weight_lines <- function(data_name, weight_name, indent = "") {
    out <- c(
      sprintf("%streatment_model <- glm(%s, data = %s, family = binomial)",
              indent, treat_formula, data_name),
      sprintf("%s%s$pX <- predict(treatment_model, type = 'response')",
              indent, data_name)
    )
    if (stabilized) {
      out <- c(
        out,
        sprintf("%snumerator_model <- glm(%s ~ 1, data = %s, family = binomial)",
                indent, exposure, data_name),
        sprintf("%s%s$pnX <- predict(numerator_model, type = 'response')",
                indent, data_name),
        sprintf("%s%s$%s <- with(%s, ifelse(%s == 1, pnX / pX, (1 - pnX) / (1 - pX)))",
                indent, data_name, weight_name, data_name, exposure)
      )
    } else {
      out <- c(
        out,
        sprintf("%s%s$%s <- with(%s, ifelse(%s == 1, 1 / pX, 1 / (1 - pX)))",
                indent, data_name, weight_name, data_name, exposure)
      )
    }
    out
  }

  fit_msm <- function(data_name, weight_name) {
    if (outcome_type == "continuous") {
      sprintf("lm(%s, data = %s, weights = %s)", msm_formula, data_name, weight_name)
    } else {
      sprintf("glm(%s, data = %s, weights = %s, family = %s)",
              msm_formula, data_name, weight_name,
              if (outcome_type == "binary") "quasibinomial" else "quasipoisson")
    }
  }

  estimate_scale <- switch(outcome_type,
                           binary     = "marginal log odds ratio",
                           poisson    = "marginal log rate ratio",
                           continuous = "average treatment effect")

  lines <- c(
    "# ==========================================================================",
    "# Inverse Probability Weighting (IPW) Estimation",
    "# Conventions from Section 3.1 of 'The Data Analyst's Guide to Cause and Effect'",
    "# ==========================================================================",
    "",
    setup$header,
    "",
    "# --- 1. Propensity Score and Weight Calculation ---",
    if (stabilized) {
      "# Stabilized weights: numerator modeled unconditionally (Section 3.1)"
    } else {
      "# Unstabilized weights (Section 3.1)"
    },
    weight_lines("d", weight_var),
    "",
    "# --- 2. Weighted Marginal Structural Model ---",
    if (include_bootstrap) {
      "# (model-based standard errors ignore weight estimation; see bootstrap below)"
    } else {
      "# (model-based standard errors ignore weight estimation)"
    },
    sprintf("msm_fit <- %s", fit_msm("d", weight_var)),
    "summary(msm_fit)",
    sprintf("ipw_estimate <- coef(msm_fit)[['%s']]", exposure),
    sprintf("cat('Estimated %s (IPW):', ipw_estimate, '\\n')", estimate_scale),
    if (outcome_type == "poisson") c(
      "# The same model's difference in mean counts",
      sprintf("ipw_means <- predict(msm_fit, newdata = data.frame(%s = c(0, 1)), type = 'response')",
              exposure),
      "ipw_difference <- ipw_means[[2]] - ipw_means[[1]]",
      "cat('Estimated difference in mean counts (IPW):', ipw_difference, '\\n')"
    )
  )

  # Section 3.1.1: Bootstrapping IPW
  if (include_bootstrap) {
    lines <- c(
      lines,
      "",
      "# --- 3. Bootstrapping IPW (Section 3.1.1) ---",
      "library(boot)",
      sprintf("n_bootstrap <- %s", format(n_bootstrap, scientific = FALSE)),
      "",
      "bootstrap_ipw <- function(data, indices) {",
      "  d_boot <- data[indices, ]",
      weight_lines("d_boot", "w_boot", indent = "  "),
      sprintf("  fit <- %s", fit_msm("d_boot", "w_boot")),
      sprintf("  return(coef(fit)[['%s']])", exposure),
      "}",
      "",
      "boot_res <- boot(data = d, statistic = bootstrap_ipw, R = n_bootstrap)",
      "boot_ci_res <- boot.ci(boot_res, type = 'norm')",
      "print(boot_ci_res)"
    )
  }

  paste(lines, collapse = "\n")
}


# ------------------------------------------------------------------------------
# Function 5: Tabulate open and closed paths between two variables in a DAG
# ------------------------------------------------------------------------------
#' Tabulate Open and Closed Paths in a DAG as a 'gt' Table
#'
#' Lists every path between two variables in a DAG, ignoring edge direction,
#' and marks each path as open or closed, either without adjustment or after
#' conditioning on an adjustment set. Open paths are highlighted in red
#' italics. Paths are found with [dagitty::paths()], and the table is built
#' with the 'gt' package.
#'
#' Without adjustment, a path is open unless it passes through a collider. With
#' adjustment, conditioning on a variable closes the paths that pass through it
#' as a non-collider, and opens paths through colliders that are in the
#' adjustment set or have a descendant in it. A good adjustment set leaves the
#' causal (directed) paths from `from` to `to` open and closes every backdoor
#' path.
#'
#' @param dag A `dagitty` object, or a character string specifying a DAG in
#'   dagitty syntax.
#' @param from Character string naming the variable that paths start from,
#'   usually the exposure. If `NULL`, the first variable marked `[exposure]` in
#'   the DAG is used.
#' @param to Character string naming the variable that paths end at, usually
#'   the outcome. If `NULL`, the first variable marked `[outcome]` in the DAG
#'   is used.
#' @param adjusted Logical. If `FALSE` (the default), paths are shown without
#'   adjustment. If `TRUE`, paths are shown after conditioning on
#'   `adjustment_set`.
#' @param adjustment_set Character vector of variables to condition on. Used
#'   only when `adjusted = TRUE`; supplying it sets `adjusted = TRUE`. If
#'   `NULL` with `adjusted = TRUE`, the first minimal adjustment set from
#'   [dagitty::adjustmentSets()] is used.
#' @param path_label Column label for the paths column, which may use Markdown.
#'   If `NULL`, it is `"Paths <from> -> <to>"`.
#' @param node_labels Logical. If `TRUE` (the default), node names in the
#'   paths, the default column label and the source note are formatted with
#'   [format_node_html()], the HTML version of the labels that
#'   [plot_dag_custom()] draws: `M_p_tp1` is shown as M with the subscript
#'   p,t+1 and `mu` as the Greek letter, and the arrows in paths are drawn as
#'   arrows. The formatting shows in HTML output, such as the
#'   RStudio viewer, R Markdown reports and [save_gt_table()]. If `FALSE`,
#'   node names are shown as they are written in the DAG.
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
#' @return A `gt_tbl` object with columns `paths` and `open` (labelled
#'   "Status", with values `"Open"` or `"Closed"`), and a source note stating
#'   the adjustment set used.
#'
#' @seealso [emit_gcomputation_script()] and [emit_ipw_script()], which adjust
#'   for the same minimal adjustment set.
#'
#' @examples
#' dag <- dagitty::dagitty("dag {
#'   X [exposure]
#'   Y [outcome]
#'
#'   Z -> X
#'   Z -> Y
#'   X -> M -> Y
#'   X -> C <- Y
#' }")
#'
#' # Open paths without adjustment: the backdoor path through Z is open
#' dag_paths_table(dag)
#'
#' # Paths after adjusting for the minimal adjustment set ({Z})
#' dag_paths_table(dag, adjusted = TRUE)
#'
#' # Paths after adjusting for a chosen set: conditioning on the collider C
#' # opens a path, and conditioning on the mediator M closes a causal path
#' dag_paths_table(dag, adjustment_set = c("Z", "M", "C"))
#'
#' # Custom variables and column label
#' dag_paths_table(dag, from = "Z", to = "Y",
#'                 path_label = gt::md("**Paths** Z to Y"))
#'
#' # --- More example DAGs ---
#' mediator_dag  <- "dag { X [exposure]; Y [outcome]; X -> M -> Y; X -> Y }"
#' mediators_dag <- "dag { X [exposure]; Y [outcome]; X -> M1 -> Y; X -> M2 -> Y; X -> Y }"
#' collider_dag  <- "dag { X [exposure]; Y [outcome]; X -> C <- Y; X -> Y }"
#' m_bias_dag    <- "dag { U1 [latent]; U2 [latent]; X [exposure]; Y [outcome];
#'                         U1 -> X; U1 -> M; U2 -> M; U2 -> Y; X -> Y }"
#'
#' # Single mediator: both causal paths are open; adjusting for M closes the
#' # indirect path, so only the direct effect would be estimated
#' dag_paths_table(mediator_dag)
#' dag_paths_table(mediator_dag, adjustment_set = "M")
#'
#' # Multiple mediators: adjusting for M1 and M2 leaves only the direct path open
#' dag_paths_table(mediators_dag)
#' dag_paths_table(mediators_dag, adjustment_set = c("M1", "M2"))
#'
#' # Collider: the path through C is closed, but adjusting for C opens it
#' dag_paths_table(collider_dag)
#' dag_paths_table(collider_dag, adjustment_set = "C")
#'
#' # M-bias: the minimal adjustment set is empty, and adjusting for M opens the
#' # path X <- U1 -> M <- U2 -> Y
#' dag_paths_table(m_bias_dag, adjusted = TRUE)
#' dag_paths_table(m_bias_dag, adjustment_set = "M")
#'
#' @importFrom gt gt cols_label tab_style cell_text cells_body opt_row_striping
#'   tab_source_note md
#' @export
dag_paths_table <- function(dag,
                            from = NULL,
                            to = NULL,
                            adjusted = FALSE,
                            adjustment_set = NULL,
                            path_label = NULL,
                            node_labels = TRUE) {

  dag <- as_dagitty(dag)
  is_name <- function(x) is.character(x) && length(x) == 1 && !is.na(x) && nzchar(x)

  if (!is.logical(adjusted) || length(adjusted) != 1 || is.na(adjusted)) {
    stop("`adjusted` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.logical(node_labels) || length(node_labels) != 1 || is.na(node_labels)) {
    stop("`node_labels` must be TRUE or FALSE.", call. = FALSE)
  }
  if (!is.null(adjustment_set)) {
    if (!is.character(adjustment_set) || anyNA(adjustment_set)) {
      stop("`adjustment_set` must be a character vector.", call. = FALSE)
    }
    adjusted <- TRUE
  }

  # Determine the variables the paths connect
  if (is.null(from)) from <- dagitty::exposures(dag)[1]
  if (is.null(to))   to   <- dagitty::outcomes(dag)[1]
  if (!is_name(from)) {
    stop("Please specify `from` or declare an exposure in the DAG.", call. = FALSE)
  }
  if (!is_name(to)) {
    stop("Please specify `to` or declare an outcome in the DAG.", call. = FALSE)
  }
  if (identical(from, to)) {
    stop("`from` and `to` must be different variables.", call. = FALSE)
  }
  missing_vars <- setdiff(c(from, to, adjustment_set), names(dag))
  if (length(missing_vars) > 0) {
    stop("Not found in DAG: ", paste(missing_vars, collapse = ", "), call. = FALSE)
  }

  # Node names as formatted HTML, or as written
  list_nodes <- function(nodes) {
    if (node_labels) nodes <- format_node_html(nodes)
    paste(nodes, collapse = ", ")
  }

  # Choose the conditioning set
  if (!adjusted) {
    z <- NULL
    note <- "Unadjusted (no variables conditioned on)."
  } else if (!is.null(adjustment_set)) {
    z <- unique(adjustment_set)
    note <- if (length(z) > 0) {
      paste0("Adjusted for: ", list_nodes(z), ".")
    } else {
      "Adjusted for: (empty set)."
    }
  } else {
    adj_sets <- dagitty::adjustmentSets(dag, exposure = from, outcome = to,
                                        type = "minimal")
    adj_sets <- lapply(adj_sets, function(s) as.character(unlist(s)))
    if (length(adj_sets) == 0) {
      warning("No valid adjustment set exists for the effect of ", from,
              " on ", to, " in this DAG; showing unadjusted paths.", call. = FALSE)
      z <- NULL
      note <- paste("Unadjusted: no valid adjustment set exists",
                    "(the effect is not identifiable by adjustment).")
    } else {
      z <- adj_sets[[1]]
      note <- if (length(z) > 0) {
        paste0("Adjusted for minimal adjustment set: ", list_nodes(z), ".")
      } else {
        "Adjusted for minimal adjustment set: (none needed)."
      }
    }
  }
  if (length(z) == 0) z <- NULL

  # List paths and their status
  p <- dagitty::paths(dag, from = from, to = to, Z = z, directed = FALSE)
  path_df <- data.frame(
    paths = as.character(unlist(p$paths)),
    open  = ifelse(as.logical(unlist(p$open)), "Open", "Closed"),
    stringsAsFactors = FALSE
  )

  if (is.null(path_label)) {
    path_label <- if (node_labels) {
      gt::html(sprintf("Paths %s &rarr; %s", format_node_html(from),
                       format_node_html(to)))
    } else {
      md(sprintf("Paths %s -> %s", from, to))
    }
  }
  if (node_labels) note <- gt::html(note)

  tbl <- gt(path_df) |>
    cols_label(paths = path_label, open = "Status") |>
    tab_style(
      style = list(cell_text(style = "italic", color = "red")),
      locations = cells_body(columns = "open",
                             rows = which(path_df$open == "Open"))
    ) |>
    opt_row_striping() |>
    tab_source_note(note)

  # Format the paths when the table is rendered, so `_data` keeps the paths
  # as dagitty writes them
  if (node_labels && nrow(path_df) > 0) {
    tbl <- gt::text_transform(tbl, cells_body(columns = "paths"),
                              fn = format_path_html)
  }
  tbl
}

# A dagitty path ("X <- Z -> Y") as HTML: node names formatted with
# format_node_html() and the edges drawn as arrows.
format_path_html <- function(paths) {
  arrows <- c("->" = "&rarr;", "<-" = "&larr;", "<->" = "&harr;",
              "--" = "&mdash;")
  vapply(paths, function(path) {
    parts <- strsplit(path, " ", fixed = TRUE)[[1]]
    is_edge <- parts %in% names(arrows)
    parts[is_edge] <- arrows[parts[is_edge]]
    parts[!is_edge] <- format_node_html(parts[!is_edge])
    paste(parts, collapse = " ")
  }, character(1), USE.NAMES = FALSE)
}
