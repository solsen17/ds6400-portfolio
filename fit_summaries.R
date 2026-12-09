#### Helpers shared by the lasso, group lasso and fusion sections ####

# CV curve: mean CV error +/- 1 SE against -log(lambda) (default, as in the course notes) or
# log(lambda) (sign = 1), with labeled lambda_min and lambda_1se lines.
# nzero (optional) is printed along the top axis, as glmnet does.
plot_cv_curve <- function(lambda, cvm, cvse, lambda_min, lambda_1se,
                          nzero = NULL, main = "", ylab = "Mean-squared error (10-fold CV)",
                          sign = -1) {
    x <- sign * log(lambda)
    op <- par(mar = c(4.5, 4.5, if (is.null(nzero)) 3 else 4.5, 1)); on.exit(par(op))
    plot(x, cvm, type = "n",
         ylim = range(cvm - cvse, cvm + cvse),
         xlab = if (sign < 0) expression(-log(lambda)) else expression(log(lambda)),
         ylab = ylab)
    title(main, line = if (is.null(nzero)) 1 else 2.5)
    segments(x, cvm - cvse, x, cvm + cvse, col = "grey60")
    points(x, cvm, pch = 20, col = "firebrick")
    abline(v = sign * log(c(lambda_min, lambda_1se)), lty = 2)
    # lambda_1se > lambda_min, so put each label on the outer side of its line
    y_lab <- par("usr")[4] - 0.06 * diff(par("usr")[3:4])
    text(sign * log(lambda_min), y_lab, expression(lambda[min]),  pos = if (sign < 0) 4 else 2)
    text(sign * log(lambda_1se), y_lab, expression(lambda["1se"]), pos = if (sign < 0) 2 else 4)
    if (!is.null(nzero)) {
        keep <- seq(1, length(x), by = max(1, floor(length(x) / 10)))
        axis(3, at = x[keep], labels = nzero[keep], tick = FALSE, line = -0.5, cex.axis = 0.8)
    }
}

# Full level effects alpha_j^full = C_j alpha_j for a deviation-coded fit.
# b_free: the 30 free coefficients (no intercept), in the column order of X_glmnet
# grp:    attr(X_dev, "assign")[-1], which factor each column belongs to
# df:     the data the contrasts were built from (for the level labels)
full_effects_dev <- function(b_free, dev_list, grp, df) {
    do.call(rbind, lapply(seq_along(dev_list), function(j) {
        f <- names(dev_list)[j]
        data.frame(factor = f,
                   level  = levels(df[[f]]),
                   effect = as.numeric(dev_list[[j]] %*% b_free[grp == j]))
    }))
}

# Full level effects for a reference-coded smurf fit, re-centered to sample-weighted deviations
# (same scale as the other two methods). Returns list(mu, effects).
full_effects_smurf <- function(b, df, facs = c("X_1", "X_2", "X_3")) {
    eff <- lapply(facs, function(f) {
        lv  <- levels(df[[f]])
        w   <- as.numeric(proportions(table(df[[f]])))
        ell <- c(0, b[paste0(f, lv[-1])])           # reference level 1 has effect 0
        data.frame(factor = f, level = lv, effect = ell - sum(w * ell), shift = sum(w * ell))
    })
    shift <- sum(sapply(eff, function(e) e$shift[1]))
    eff <- do.call(rbind, lapply(eff, function(e) e[, c("factor", "level", "effect")]))
    list(mu = unname(b[1]) + shift, effects = eff)
}

# Selection and fusion summaries from the full effects
#   selected: any level effect differs from 0
#   groups:   number of distinct level effects (values within tol are fused)
n_groups <- function(v, tol) 1 + sum(diff(sort(v)) > tol)
summarise_effects <- function(effects, tol = 1e-8) {
    by_f <- split(effects$effect, factor(effects$factor, levels = unique(effects$factor)))
    list(selected = names(by_f)[sapply(by_f, function(v) any(abs(v) > tol))],
         groups   = sapply(by_f, n_groups, tol = tol))
}

# Table 2 rows: one per lambda
lambda_row <- function(label, value, nonzero, effects, tol = 1e-8) {
    s <- summarise_effects(effects, tol)
    data.frame(lambda   = label,
               value    = value,
               nonzero  = nonzero,
               selected = if (length(s$selected)) paste(s$selected, collapse = ", ") else "none",
               groups   = paste(s$groups, collapse = " / "))
}

# Table 3 data: one row per level, one column per lambda, with mu on top
# (values within tol of zero are set to exactly 0 so they don't print as -0.000)
effects_wide <- function(mu_1se, eff_1se, mu_min, eff_min, tol = 1e-8) {
    zap <- function(x) ifelse(abs(x) < tol, 0, x)
    rbind(data.frame(factor = "Intercept", level = "\u03bc",
                     lambda_1se = mu_1se, lambda_min = mu_min),
          data.frame(factor = eff_1se$factor, level = eff_1se$level,
                     lambda_1se = zap(eff_1se$effect), lambda_min = zap(eff_min$effect)))
}

# Table 2 as a gt table
gt_lambda_table <- function(tab) {
    tab$lambda <- ifelse(tab$lambda == "lambda_1se", "$\\lambda_{1se}$", "$\\lambda_{min}$")
    tab |>
        gt() |>
        fmt_markdown(columns = lambda) |>
        fmt_number(columns = value, n_sigfig = 3) |>
        cols_label(lambda   = "Penalty",
                   value    = md("$\\lambda$"),
                   nonzero  = "Nonzero coefficients",
                   selected = "Factors selected",
                   groups   = md("Distinct level effects: $X_1$ / $X_2$ / $X_3$"))
}

# Table 3 as a gt table, grouped by factor, with zero effects greyed out
gt_effects_table <- function(tab) {
    tab |>
        gt(groupname_col = "factor", rowname_col = "level") |>
        fmt_number(columns = c(lambda_1se, lambda_min), decimals = 3) |>
        cols_label(lambda_1se = md("$\\lambda_{1se}$"),
                   lambda_min = md("$\\lambda_{min}$")) |>
        tab_style(style = cell_text(color = "grey60"),
                  locations = cells_body(columns = lambda_1se, rows = lambda_1se == 0)) |>
        tab_style(style = cell_text(color = "grey60"),
                  locations = cells_body(columns = lambda_min, rows = lambda_min == 0))
}
