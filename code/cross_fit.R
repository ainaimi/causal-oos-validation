# cross_fit.R
# Cross-fitting (single cross-fitting).
# Split into K folds. For each fold, fit the propensity score and outcome
# models on the other K - 1 folds (the same folds for both models) and predict
# into the held-out fold. Every observation receives out-of-fold predictions.
# Two aggregations are computed from the same fit:
#   pooled    (DML2): estimate once on the stacked full data  -> estimate_cross_fit()
#   fold-wise (DML1): estimate within each fold and average   -> estimate_cross_fit_fw()
# Implemented with CV.SuperLearner, whose outer folds serve as the cross-fitting
# folds. The held-out outcomes are never used to score the models.

library(tidyverse)
library(SuperLearner)

#' Fit nuisance functions with out-of-fold predictions for every observation
#' @param data Full dataset
#' @param X_names Names of covariate columns
#' @param K Number of folds
#' @param sl_lib Super Learner library
#' @return List with data + predictions and fold assignments
fit_cross_fit <- function(data, X_names, K = sim_config$K, sl_lib = sim_config$sl_lib) {
  n <- nrow(data)
  X <- as.data.frame(data[, X_names])

  # Shared folds for the propensity score and outcome models
  folds <- sort(seq_len(n) %% K) + 1
  fold_index <- split(seq_len(n), folds)

  # Propensity score: out-of-fold Super Learner predictions
  ps_cv <- CV.SuperLearner(
    Y = data$A, X = X,
    family = binomial(), SL.library = sl_lib,
    cvControl = list(V = K, validRows = fold_index),
    saveAll = FALSE
  )
  ps_hat <- truncate_ps(as.numeric(ps_cv$SL.predict))

  # Outcome model: keep the fold-specific fits for counterfactual predictions
  X_with_A <- as.data.frame(cbind(X, A = data$A))
  outcome_cv <- CV.SuperLearner(
    Y = data$Y, X = X_with_A,
    family = gaussian(), SL.library = sl_lib,
    cvControl = list(V = K, validRows = fold_index),
    control = list(saveFitLibrary = TRUE),  # keep fold fits so predict() works
    saveAll = TRUE
  )

  mu0_hat <- numeric(n)
  mu1_hat <- numeric(n)
  for (k in seq_len(K)) {
    idx <- fold_index[[k]]
    fit_k <- outcome_cv$AllSL[[k]]   # trained on all folds except k
    X_k0 <- X_with_A[idx, ]; X_k0$A <- 0
    X_k1 <- X_with_A[idx, ]; X_k1$A <- 1
    mu0_hat[idx] <- predict(fit_k, newdata = X_k0, onlySL = TRUE)$pred[, 1]
    mu1_hat[idx] <- predict(fit_k, newdata = X_k1, onlySL = TRUE)$pred[, 1]
  }

  list(
    data = add_predictions(data, ps_hat, mu0_hat, mu1_hat),
    folds = folds,
    K = K,
    method = "cross_fit"
  )
}

#' Pooled aggregation (DML2): estimate once on the full data
#' @param fit_obj Output from fit_cross_fit
#' @param estimator Function: estimate_aipw or estimate_tmle
estimate_cross_fit <- function(fit_obj, estimator) {
  est <- estimator(fit_obj$data)
  list(
    ate = est$ate,
    se = est$se,
    n_est = nrow(fit_obj$data),
    method = "cross_fit"
  )
}

#' Fold-wise aggregation (DML1): estimate within each fold, then average
#' Folds are of equal size, so the average of K fold-specific estimates has
#' variance sum(se_k^2) / K^2.
#' @param fit_obj Output from fit_cross_fit
#' @param estimator Function: estimate_aipw or estimate_tmle
estimate_cross_fit_fw <- function(fit_obj, estimator) {
  data <- fit_obj$data
  folds <- fit_obj$folds
  K <- fit_obj$K

  fold_results <- map_dfr(seq_len(K), function(k) {
    est <- estimator(data[folds == k, ])
    tibble(fold = k, n = sum(folds == k), ate = est$ate, se = est$se)
  })

  list(
    ate = mean(fold_results$ate),
    se = sqrt(sum(fold_results$se^2)) / K,
    n_est = nrow(data),
    fold_results = fold_results,
    method = "cross_fit_fw"
  )
}
