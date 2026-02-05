# sample_split.R
# Sample splitting: train nuisance on K-1 folds, predict on held-out fold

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

#' Fit nuisance functions and cache predictions (sample splitting)
#' @param data Full dataset
#' @param X_names Names of covariate columns
#' @param K Number of folds
#' @param sl_lib SuperLearner library
#' @return List with data + predictions, fold info
fit_sample_split <- function(data, X_names, K = 3, sl_lib = sl_lib) {
  n <- nrow(data)
  folds <- create_folds(n, K)

  # Initialize prediction vectors
  ps_hat <- numeric(n)
  mu0_hat <- numeric(n)
  mu1_hat <- numeric(n)

  # Store fold-specific data indices for later estimation
  fold_indices <- vector("list", K)

  for (k in 1:K) {
    train_idx <- folds != k
    test_idx <- folds == k
    fold_indices[[k]] <- which(test_idx)

    train_data <- data[train_idx, ]
    test_data <- data[test_idx, ]

    X_train <- as.data.frame(train_data[, X_names])
    X_test <- as.data.frame(test_data[, X_names])

    # Fit propensity score
    ps_fit <- SuperLearner(
      Y = train_data$A,
      X = X_train,
      family = binomial(),
      SL.library = sl_lib
    )
    ps_hat[test_idx] <- predict(ps_fit, X_test, onlySL = TRUE)$pred[, 1]

    # Fit outcome model
    outcome_fit <- SuperLearner(
      Y = train_data$Y,
      X = as.data.frame(cbind(X_train, A = train_data$A)),
      family = gaussian(),
      SL.library = sl_lib
    )
    mu0_hat[test_idx] <- predict(outcome_fit,
                                  as.data.frame(cbind(X_test, A = 0)),
                                  onlySL = TRUE)$pred[, 1]
    mu1_hat[test_idx] <- predict(outcome_fit,
                                  as.data.frame(cbind(X_test, A = 1)),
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
      mu_hat = ifelse(A == 1, mu1_hat, mu0_hat),
      fold = folds
    )

  list(
    data = data_with_preds,
    fold_indices = fold_indices,
    K = K,
    method = "sample_split"
  )
}

#' Estimate ATE using sample splitting (fold-specific estimates, then average)
#' @param fit_obj Output from fit_sample_split
#' @param estimator Function: estimate_aipw or estimate_tmle
#' @return List with fold-specific and combined estimates
estimate_sample_split <- function(fit_obj, estimator) {
  data <- fit_obj$data
  K <- fit_obj$K
  fold_indices <- fit_obj$fold_indices

  fold_results <- map(1:K, function(k) {
    fold_data <- data[fold_indices[[k]], ]
    est <- estimator(fold_data)
    list(fold = k, n = nrow(fold_data), ate = est$ate, se = est$se)
  })

  # Combine fold-specific estimates
  ates <- map_dbl(fold_results, "ate")
  ses <- map_dbl(fold_results, "se")

  combined_ate <- mean(ates)
  combined_se <- sqrt(sum(ses^2)) / K

  list(
    fold_results = fold_results,
    ate = combined_ate,
    se = combined_se,
    method = "sample_split",
    estimator = deparse(substitute(estimator))
  )
}
