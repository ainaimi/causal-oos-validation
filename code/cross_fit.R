# cross_fit.R
# Cross-fitting (DML-style): PS and outcome trained/predicted on different folds

library(tidyverse)
library(SuperLearner)

# SuperLearner library
sl_lib <- c("SL.glm", "SL.glmnet", "SL.ranger", "SL.xgboost", "SL.nnet")

#' Create fold assignments
#' @param n Sample size
#' @param K Number of folds
#' @return Vector of fold assignments (1 to K)
create_folds <- function(n, K = 3) {
  sample(rep(1:K, length.out = n))
}

#' Fit nuisance functions and cache predictions (cross-fitting with rotation)
#' @param data Full dataset
#' @param X_names Names of covariate columns
#' @param K Number of folds (>= 3)
#' @param sl_lib SuperLearner library
#' @return List with data + predictions
#'
#' Rotation scheme (K folds):
#'   Train on fold k -> predict PS on fold (k mod K) + 1,
#'                      predict outcome on fold ((k+1) mod K) + 1
#'   This ensures PS and outcome predictions come from different training folds.
fit_cross_fit <- function(data, X_names, K = 3, sl_lib = sl_lib) {
  n <- nrow(data)
  if (K < 3) stop("K must be >= 3 for cross-fitting rotation")
  folds <- create_folds(n, K)

  # Build rotation: train on k, predict PS on next fold, outcome on fold after
  rotation <- lapply(1:K, function(k) {
    list(
      train = k,
      ps_pred = (k %% K) + 1,
      outcome_pred = ((k + 1) %% K) + 1
    )
  })

  # Fit models on each fold
  models <- lapply(1:K, function(k) {
    train_data <- data[folds == k, ]
    X_train <- as.data.frame(train_data[, X_names])

    ps_fit <- SuperLearner(
      Y = train_data$A,
      X = X_train,
      family = binomial(),
      SL.library = sl_lib
    )

    outcome_fit <- SuperLearner(
      Y = train_data$Y,
      X = as.data.frame(cbind(X_train, A = train_data$A)),
      family = gaussian(),
      SL.library = sl_lib
    )

    list(ps_fit = ps_fit, outcome_fit = outcome_fit)
  })

  # Initialize prediction vectors
  ps_hat <- numeric(n)
  mu0_hat <- numeric(n)
  mu1_hat <- numeric(n)

  # Apply rotation
  for (r in rotation) {
    ps_fit <- models[[r$train]]$ps_fit
    outcome_fit <- models[[r$train]]$outcome_fit

    # Predict PS
    ps_idx <- folds == r$ps_pred
    X_ps <- as.data.frame(data[ps_idx, X_names])
    ps_hat[ps_idx] <- predict(ps_fit, X_ps, onlySL = TRUE)$pred[, 1]

    # Predict outcome
    out_idx <- folds == r$outcome_pred
    X_out <- as.data.frame(data[out_idx, X_names])
    mu0_hat[out_idx] <- predict(outcome_fit,
                                 as.data.frame(cbind(X_out, A = 0)),
                                 onlySL = TRUE)$pred[, 1]
    mu1_hat[out_idx] <- predict(outcome_fit,
                                 as.data.frame(cbind(X_out, A = 1)),
                                 onlySL = TRUE)$pred[, 1]
  }

  # Truncate propensity scores
  ps_hat <- pmax(pmin(ps_hat, 0.99), 0.01)

  # Combine predictions with data
  data_with_preds <- data %>%
    mutate(
      ps_hat = ps_hat,
      mu0_hat = mu0_hat,
      mu1_hat = mu1_hat,
      mu_hat = ifelse(A == 1, mu1_hat, mu0_hat)
    )

  list(
    data = data_with_preds,
    folds = folds,
    K = K,
    rotation = rotation,
    method = "cross_fit"
  )
}

#' Estimate ATE using cross-fitting predictions (full data)
#' @param fit_obj Output from fit_cross_fit
#' @param estimator Function: estimate_aipw or estimate_tmle
#' @return List with ATE estimate
estimate_cross_fit <- function(fit_obj, estimator) {
  est <- estimator(fit_obj$data)

  list(
    ate = est$ate,
    se = est$se,
    method = "cross_fit",
    estimator = deparse(substitute(estimator))
  )
}
