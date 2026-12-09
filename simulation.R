# simulation.R
# Support functions for the Final Exam simulation (from Simulation_Support.qmd).
# Load with: source("simulation.R")
#
# Sourcing this file only defines functions and `true_groups`; it does not run
# the simulation. Call run_simulation() to run it.

# ---- Required packages -------------------------------------------------------
library(grpreg)
library(glmnet)
library(dplyr)
library(smurf)
# fit_fusion() also uses callr (called as callr::r, so it is not attached here)

# ---- True groups used to score fusions --------------------------------------
true_groups <- list(X_1 = rep(1, 3),
                    X_2 = c(1, 2, 2, 3, 3, 3, 4, 4, 4, 4),
                    X_3 = rep(1, 20))

# ---- Data generation ---------------------------------------------------------
# Generate data for 'n' observations, redrawing until every factor level
# appears at least twice (needed by smurf during cross validation)
generate_data <- function(n = 200){

    redraws <- 0 # count datasets discarded for an empty level

    repeat {
        # generate categorical variables for dataset
        # add prob = c(p, p, p) to adjust group representation
        X_1 <- factor(sample(1:3,  n, replace = TRUE), levels = 1:3)
        X_2 <- factor(sample(1:10, n, replace = TRUE), levels = 1:10)
        X_3 <- factor(sample(1:20, n, replace = TRUE), levels = 1:20)

        # keep the draw only if every level of every factor has at least two observations
        if (all(sapply(list(X_1, X_2, X_3), function(f) all(table(f) >= 2)))) break
        redraws <- redraws + 1
    }

    # generate outcome variable based on X_2 values plus random noise
    Y <- ifelse(X_2 == 1, 0.5,
         ifelse(X_2 %in% 2:3, 1,
         ifelse(X_2 %in% 4:6, 1.75, 2.75))) + rnorm(n)

    # combine data to one data frame, record redraws, and return
    out <- data.frame(Y, X_1, X_2, X_3)
    attr(out, "redraws") <- redraws
    out
}

# ---- Contrasts for deviation parameterization -------------------------------
# Calculates the weights and places them within a matrix that represents the
# mapping from the categories to the derived features
pop_contrasts <- function(x) {
    w <- table(x) |> proportions()
    k <- length(w)
    C <- diag(k)[, -1, drop = FALSE]
    C[1, ] <- -w[-1] / w[1]
    colnames(C) <- levels(x)[-1]
    C
}

# ---- Design matrices and train/test sets ------------------------------------
make_design <- function(training_data, testing_data, form = ~ X_1 + X_2 + X_3){
    dev_list <- lapply(training_data[c("X_1", "X_2", "X_3")], pop_contrasts)
    MM <- model.matrix(form, data = training_data, contrasts.arg = dev_list)
    list(X_train = MM[, -1], # drop intercept column
         Y_train = training_data$Y,
         X_test = model.matrix(form, data = testing_data, contrasts.arg = dev_list)[, -1],
         Y_test = testing_data$Y,
         grp = attr(MM, "assign")[-1],
         dev_list = dev_list,
         train_df = training_data,
         test_df = testing_data)
}

# ---- Model fits: return coefficients and predictions ------------------------

# 1. Lasso
fit_lasso <- function(d, s = "lambda.1se"){
    cv <- cv.glmnet(d$X_train, d$Y_train, alpha = 1, nfolds = 10)
    list(b = coef(cv, s = s)[, 1],
         yhat = as.numeric(predict(cv, newx = d$X_test, s = s)))
}

# 2. Group lasso
fit_group_lasso <- function(d){
    cv <- cv.grpreg(d$X_train, d$Y_train, group = d$grp, penalty = "grLasso", nfolds = 10)
    # compute lambda.1se the way glmnet does
    i_min <- cv$min
    lambda_1se <- max(cv$lambda[cv$cve <= cv$cve[i_min] + cv$cvse[i_min]])
    list(b = coef(cv, lambda = lambda_1se),
         yhat = as.numeric(predict(cv, X = d$X_test, lambda = lambda_1se)))
}

# 3. Generalized fused lasso (smurf)
fit_fusion <- function(d, max_tries = 5, max_socket_tries = 5){
    form <- Y ~ p(X_1, pen = "gflasso") + p(X_2, pen = "gflasso") + p(X_3, pen = "gflasso")
    attempt <- 1        # fold attempts: a new seed gives new folds
    socket_fails <- 0   # port failures: same seed, new random port

    repeat {
        cv <- tryCatch(
            callr::r(function(form, train_df, seed) {
                library(smurf)
                set.seed(seed) # needed: smurf's fold assignment uses sample() in a fresh R process
                glmsmurf(formula = form, family = gaussian(), data = train_df,
                         pen.weights = "stand", lambda = "cv1se.mse",
                         control = list(k = 10, reest = FALSE, ncores = 10))
            },
            args = list(form = form, train_df = d$train_df, seed = 16 + attempt)),
            error = function(e) e)

        if (!inherits(cv, "error")) break

        msg <- paste(conditionMessage(cv),
                     if (!is.null(cv$parent)) conditionMessage(cv$parent))

        if (grepl("server socket|cannot be opened", msg) && socket_fails < max_socket_tries) {
            socket_fails <- socket_fails + 1   # temporary: retry the same seed
            Sys.sleep(2)
        } else if (grepl("levels are missing", msg) && attempt < max_tries) {
            attempt <- attempt + 1             # data-related: retry with new folds
        } else {
            stop(cv)                           # anything else: stop and show the error
        }
    }

    list(b = coef(cv),
         yhat = as.numeric(predict(cv, newdata = d$test_df, type = "response")),
         eff = smurf_effects(coef(cv), d$train_df),
         retries = attempt - 1)
}

# ---- Effect recovery ---------------------------------------------------------

# Convert smurf (reference-coded) coefficients to deviation effects
smurf_effects <- function(b, df, facs = c("X_1", "X_2", "X_3")){
    alpha <- lapply(facs, function(f){
        lv <- levels(df[[f]]); p <- as.numeric(proportions(table(df[[f]])))
        ell <- c(0, b[paste0(f, lv[-1])])
        setNames(ell - sum(p*ell), lv)
    })
    names(alpha) <- facs
    shift <- sum(sapply(facs, function(f){
        p <- as.numeric(proportions(table(df[[f]])))
        ell <- c(0, b[paste0(f, levels(df[[f]])[-1])]); sum(p*ell)
    }))
    list(mu = unname(b[1]) + shift, alpha = alpha)
}

# Recover the full effects vector (including level 1) for the lasso variants
get_full_effects <- function(b, contr_list){
    alpha <- lapply(names(contr_list), function(f){ # for each group, recover
        C <- contr_list[[f]]              # get the contrasts weights
        free <- b[paste0(f, colnames(C))] # alpha_j2, ..., alpha_jk
        a1 <- sum(C[1, ] * free)          # level 1 from constraint with contrast weights
        setNames(c(a1, free), c("1", colnames(C)))
    })
    names(alpha) <- names(contr_list)
    list(mu = unname(b[1]), alpha = alpha)
}

# ---- Summary metrics ---------------------------------------------------------

compute_metrics <- function(a, truth, tol = 1e-8){
    pairs <- combn(length(a), 2) # every pair of levels as a matrix
    fused_hat <- abs(a[pairs[1, ]] - a[pairs[2, ]]) < tol # estimated fusions (with float tolerance)
    fused_truth <- truth[pairs[1, ]] == truth[pairs[2, ]] # true fusions
    c(selected = any(abs(a) > tol),                  # any nonzero level effect
      n_groups = length(unique(round(a, 8))),        # number of distinct values
      correct_fusions = sum(fused_hat & fused_truth),
      false_fusions = sum(fused_hat & !fused_truth),
      missed_fusions = sum(!fused_hat & fused_truth),
      n_true_fused = sum(fused_truth),               # denominator for fusion sensitivity
      n_true_sep = sum(!fused_truth)                 # denominator for false-fusion rate
    )
}

score_effects <- function(effects, method, rep, tol = 1e-8, truth = true_groups){
    do.call(rbind, lapply(names(truth), function(f){
        m <- compute_metrics(effects$alpha[[f]], truth[[f]], tol = tol)
        data.frame(rep = rep, method = method, factor = f, t(m))
    }))
}

# ---- Full simulation ---------------------------------------------------------
# Runs the full simulation. With the defaults it reproduces the original run
# (seed 17, 500 reps, n_train = 200, n_test = 1000). This takes a while.
run_simulation <- function(n_sims = 500,
                           seed = 17,
                           n_train = 200,
                           n_test = 1000,
                           tol = 1e-8,
                           methods = list(lasso = fit_lasso,
                                          group_lasso = fit_group_lasso,
                                          fusion = fit_fusion),
                           checkpoint_every = 50,
                           checkpoint_file = "sim2_checkpoint.rds",
                           results_file = "sim2_results.rds"){

    set.seed(seed)

    testing_data <- generate_data(n_test) # same test set for every replicate
    train_sets <- replicate(n_sims, generate_data(n_train), simplify = FALSE)

    results <- list()   # selection and fusion metrics
    mse_rows <- list()  # test MSEs
    effects <- list()   # effects, in case we want to visualize
    fuse_count <- lapply(methods, function(m) matrix(0, 10, 10)) # X_2 fusions for heatmap

    run_time <- system.time(for(i in 1:n_sims){

        d <- make_design(train_sets[[i]], testing_data)

        for(m in names(methods)){
            tm <- system.time(fit <- methods[[m]](d))
            eff <- if(!is.null(fit$eff)) fit$eff else get_full_effects(fit$b, d$dev_list)

            results[[length(results) + 1]] <- score_effects(eff, m, i, tol)
            mse_rows[[length(mse_rows) + 1]] <- data.frame(
                rep = i, method = m,
                test_mse = mean((d$Y_test - fit$yhat)^2),
                seconds = unname(tm["elapsed"]),
                fold_retries = if (is.null(fit$retries)) 0 else fit$retries)
            effects[[length(effects) + 1]] <- list(rep = i, method = m, mu = eff$mu, alpha = eff$alpha)

            a <- eff$alpha$X_2
            fuse_count[[m]] <- fuse_count[[m]] + outer(a, a, function(x, y) abs(x - y) < tol)
        }

        # checkpoint
        if(!is.null(checkpoint_file) && i %% checkpoint_every == 0){
            saveRDS(list(results = results,
                         mse_rows = mse_rows,
                         effects = effects,
                         fuse_count = fuse_count,
                         i = i,
                         rng = .Random.seed),
                    checkpoint_file)
            message("Checkpoint saved at replicate ", i)
        }
    })

    out <- list(sim_results = do.call(rbind, results),
                mse_df = do.call(rbind, mse_rows),
                effects = effects,
                P_fuse = lapply(fuse_count, function(M) M / n_sims),
                n_sims = n_sims,
                seed = seed,
                run_time = run_time,
                session = sessionInfo())

    if(!is.null(results_file)) saveRDS(out, results_file)
    out
}
