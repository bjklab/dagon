# Format DAG node names as plotmath labels

Turns node names written with underscore subscripts into
[plotmath](https://rdrr.io/r/grDevices/plotmath.html) expressions, so
plots show real subscripts and Greek letters.
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
uses it to label nodes, and the posterior plots in
[`dag_to_report()`](https://bjklab.github.io/dagon/reference/dag_to_report.md)
reports use `format_formula_label()` for their legends.

## Usage

``` r
format_node_label(x)

format_formula_label(formula)

format_node_html(x)
```

## Arguments

- x:

  A character vector of node names.

- formula:

  A model formula, or a character vector of formulas written as text
  (such as `"Y ~ X + M_p_t"`).

## Value

`format_node_label()` returns a character vector of plotmath
expressions, the same length as `x`. Use `parse(text = ...)` to turn
them into expressions, or pass them to a ggplot2 text layer with
`parse = TRUE`.

`format_formula_label()` returns a character vector of plotmath
expressions, one per formula, with each variable formatted by
`format_node_label()` and `~` drawn as a tilde. Use it to label the
models in a plot legend, e.g.
`scale_colour_discrete(labels = function(x) parse(text = format_formula_label(x)))`.

`format_node_html()` returns a character vector of HTML, the same length
as `x`, following the same conventions: subscripts in `<sub>` tags
(`M_p_tp1` becomes `M<sub>p,t+1</sub>`) and Greek letter names as Greek
letters.
[`dag_paths_table()`](https://bjklab.github.io/dagon/reference/dag_paths_table.md)
uses it to format the node names in its *gt* tables. Text that is not
part of the conventions is escaped, so the result is safe to pass to
[`gt::html()`](https://gt.rstudio.com/reference/html.html).

## Details

The naming conventions are:

- **Subscripts.** Each underscore starts a subscript: `X_t` becomes
  \\X_t\\ (`X[t]`), and `M_p_t` becomes \\M\_{p,t}\\ (`M[p*","*t]`),
  with no space after the comma. Any number of subscripts can be given.

- **Offsets.** A subscript that ends in `p` or `m` followed by digits,
  after at least one other character, adds or subtracts that number:
  `M_p_tp1` becomes \\M\_{p,t+1}\\ (`M[p*","*t+"1"]`) and `Y_tm2`
  becomes \\Y\_{t-2}\\ (`Y[t - "2"]`).

- **Greek letters.** The name of a Greek letter is drawn as that letter,
  in the case it is written: `mu_p_t` becomes \\\mu\_{p,t}\\, `Sigma`
  becomes \\\Sigma\\, and `X_alpha` becomes \\X\_\alpha\\. Capital
  letters such as `Mu`, `Alpha` or `Beta` look the same as the Latin
  letters M, A and B, so use lower case (`mu`) for the Greek look.

A name with no underscore and no Greek letter, such as `X` or `M1`, is
drawn as it is. Parts of a name that contain digits (`M1`, the `1` in
`t+1`) are written as plotmath strings (`"M1"`), because plotmath draws
the digits of symbols and numbers in plain type even inside `bold()`, as
[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md)
draws its labels. A name that cannot be made into a plotmath expression
(for example `X__t`) is drawn as plain text.

## See also

[`plot_dag_custom()`](https://bjklab.github.io/dagon/reference/plot_dag_custom.md),
whose `node_labels` argument uses these labels.

## Examples

``` r
format_node_label(c("X", "M_p_t", "M_p_tp1", "Y_tm1", "mu_p_t", "Sigma"))
#> [1] "X"                  "M[p*\",\"*t]"       "M[p*\",\"*t+\"1\"]"
#> [4] "Y[t-\"1\"]"         "mu[p*\",\"*t]"      "Sigma"             

# Use the labels in any ggplot2 plot
library(ggplot2)
nodes <- data.frame(name = c("X_t", "M_p_tp1", "mu_p"), x = 1:3, y = 1)
ggplot(nodes, aes(x, y, label = format_node_label(name))) +
  geom_text(parse = TRUE, size = 6) +
  theme_void()


format_formula_label("Y_t ~ X_t + M_p_tm1")
#> [1] "Y[t] %~% X[t] + M[p * \",\" * t - \"1\"]"
format_formula_label(Y ~ X + Z)
#> [1] "Y %~% X + Z"
format_node_html(c("X", "M_p_tp1", "mu_p_t"))
#> [1] "X"                    "M<sub>p,t+1</sub>"    "&#956;<sub>p,t</sub>"
```
