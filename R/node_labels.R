#' Format DAG node names as plotmath labels
#'
#' Turns node names written with underscore subscripts into
#' [plotmath][grDevices::plotmath] expressions, so plots show real
#' subscripts and Greek letters. [plot_dag_custom()] uses it to label nodes,
#' and the posterior plots in [dag_to_report()] reports use
#' `format_formula_label()` for their legends.
#'
#' The naming conventions are:
#'
#' * **Subscripts.** Each underscore starts a subscript: `X_t` becomes
#'   \eqn{X_t} (`X[t]`), and `M_p_t` becomes \eqn{M_{p,t}}
#'   (`M[p*","*t]`), with no space after the comma. Any number of
#'   subscripts can be given.
#' * **Offsets.** A subscript that ends in `p` or `m` followed by digits,
#'   after at least one other character, adds or subtracts that number:
#'   `M_p_tp1` becomes \eqn{M_{p,t+1}} (`M[p*","*t+"1"]`) and `Y_tm2`
#'   becomes \eqn{Y_{t-2}} (`Y[t - "2"]`).
#' * **Greek letters.** The name of a Greek letter is drawn as that letter,
#'   in the case it is written: `mu_p_t` becomes \eqn{\mu_{p,t}}, `Sigma`
#'   becomes \eqn{\Sigma}, and `X_alpha` becomes \eqn{X_\alpha}. Capital
#'   letters such as `Mu`, `Alpha` or `Beta` look the same as the Latin
#'   letters M, A and B, so use lower case (`mu`) for the Greek look.
#'
#' A name with no underscore and no Greek letter, such as `X` or `M1`, is
#' drawn as it is. Parts of a name that contain digits (`M1`, the `1` in
#' `t+1`) are written as plotmath strings (`"M1"`), because plotmath draws
#' the digits of symbols and numbers in plain type even inside `bold()`, as
#' [plot_dag_custom()] draws its labels. A name that cannot be made into a
#' plotmath expression (for example `X__t`) is drawn as plain text.
#'
#' @param x A character vector of node names.
#'
#' @return `format_node_label()` returns a character vector of plotmath
#'   expressions, the same length as `x`. Use `parse(text = ...)` to turn
#'   them into expressions, or pass them to a ggplot2 text layer with
#'   `parse = TRUE`.
#'
#' @examples
#' format_node_label(c("X", "M_p_t", "M_p_tp1", "Y_tm1", "mu_p_t", "Sigma"))
#'
#' # Use the labels in any ggplot2 plot
#' library(ggplot2)
#' nodes <- data.frame(name = c("X_t", "M_p_tp1", "mu_p"), x = 1:3, y = 1)
#' ggplot(nodes, aes(x, y, label = format_node_label(name))) +
#'   geom_text(parse = TRUE, size = 6) +
#'   theme_void()
#'
#' @seealso [plot_dag_custom()], whose `node_labels` argument uses these
#'   labels.
#' @export
format_node_label <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (!is.character(x)) {
    stop("`x` must be a character vector of node names.", call. = FALSE)
  }
  out <- vapply(x, format_one_node_label, character(1), USE.NAMES = FALSE)
  out[is.na(x)] <- NA_character_
  out
}

#' @rdname format_node_label
#'
#' @param formula A model formula, or a character vector of formulas written
#'   as text (such as `"Y ~ X + M_p_t"`).
#'
#' @return `format_formula_label()` returns a character vector of plotmath
#'   expressions, one per formula, with each variable formatted by
#'   `format_node_label()` and `~` drawn as a tilde. Use it to label the
#'   models in a plot legend, e.g.
#'   `scale_colour_discrete(labels = function(x) parse(text = format_formula_label(x)))`.
#'
#' @examples
#' format_formula_label("Y_t ~ X_t + M_p_tm1")
#' format_formula_label(Y ~ X + Z)
#' @export
format_formula_label <- function(formula) {
  if (inherits(formula, "formula")) {
    formula <- paste(deparse(formula, width.cutoff = 500L), collapse = " ")
  }
  if (is.factor(formula)) formula <- as.character(formula)
  if (!is.character(formula)) {
    stop("`formula` must be a formula or a character vector.", call. = FALSE)
  }
  vapply(formula, format_one_formula_label, character(1), USE.NAMES = FALSE)
}

# Plotmath for one node name; plain text when the conventions do not apply.
format_one_node_label <- function(name) {
  if (is.na(name)) return(NA_character_)
  parts <- strsplit(name, "_", fixed = TRUE)[[1]]
  if (length(parts) == 0 || any(parts == "") || endsWith(name, "_")) {
    return(plotmath_text(name))
  }

  base <- plotmath_token(parts[1])
  subs <- vapply(parts[-1], format_subscript, character(1), USE.NAMES = FALSE)

  label <- if (length(subs) == 0) {
    base
  } else if (length(subs) == 1) {
    paste0(base, "[", subs, "]")
  } else {
    # Joined with a comma string rather than list(), which puts a space after
    # each comma
    paste0(base, "[", paste(subs, collapse = "*\",\"*"), "]")
  }

  label
}

# One subscript: a trailing p<digits> or m<digits> after another character is
# an offset, so "tp1" becomes t + "1" and "tm2" becomes t - "2".
format_subscript <- function(sub) {
  offset <- regmatches(sub, regexec("^(.+)([pm])([0-9]+)$", sub))[[1]]
  if (length(offset) == 0) return(plotmath_token(sub))
  paste0(plotmath_token(offset[2]), if (offset[3] == "p") "+" else "-",
         plotmath_token(offset[4]))
}

# A name drawn as a plotmath symbol (so Greek letter names become letters),
# or as a string when it has a digit or is not a valid R name: plotmath draws
# the digits of symbols and numbers in plain type even inside bold(), but
# bolds strings.
plotmath_token <- function(token) {
  greek_variants <- c("theta1", "phi1", "sigma1", "omega1", "Upsilon1")
  is_name <- make.names(token) == token
  if (token %in% greek_variants || (is_name && !grepl("[0-9]", token))) {
    return(token)
  }
  plotmath_text(token)
}

# Plotmath for one formula written as text: each variable formatted, ~ shown
# as a tilde (plotmath draws a bare ~ as a space).
format_one_formula_label <- function(text) {
  if (is.na(text)) return(NA_character_)
  expr <- tryCatch(str2lang(text), error = function(e) NULL)
  if (is.null(expr)) return(plotmath_text(text))
  as_text <- function(e) {
    paste(deparse(relabel_expression(e), width.cutoff = 500L), collapse = " ")
  }
  if (is.call(expr) && identical(expr[[1]], as.symbol("~"))) {
    # Joined as text: building the %~% call would make deparse() add
    # parentheses around the right-hand side, which plotmath would draw.
    # A one-sided formula (~ X) has an empty left-hand side.
    lhs <- if (length(expr) == 3) as_text(expr[[2]]) else "\"\""
    return(paste(lhs, "%~%", as_text(expr[[length(expr)]])))
  }
  as_text(expr)
}

relabel_expression <- function(expr) {
  if (is.symbol(expr)) {
    return(str2lang(format_one_node_label(as.character(expr))))
  }
  if (!is.call(expr)) return(expr)
  if (identical(expr[[1]], as.symbol("~"))) expr[[1]] <- as.symbol("%~%")
  for (i in seq_along(expr)[-1]) {
    expr[[i]] <- relabel_expression(expr[[i]])
  }
  expr
}

is_single_expression <- function(text) {
  parsed <- tryCatch(parse(text = text, keep.source = FALSE),
                     error = function(e) NULL)
  length(parsed) == 1
}

# A plotmath string constant, drawn as the text itself
plotmath_text <- function(text) {
  paste(deparse(text), collapse = "")
}
