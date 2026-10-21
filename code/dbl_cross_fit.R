# dbl_cross_fit.R
# Double cross-fitting.
# Split into K >= 3 folds. For each estimation fold, the propensity score model
# and the outcome model are fit on different folds, each disjoint from the
# estimation fold. With K = 3: train both models in fold i, predict the
# propensity score in fold j and the outcome in fold k, and rotate over
# (i, j, k). Out-of-fold predictions are stacked and the ATE is estimated once
# on the full data. Each model trains on n/K observations.

library(tidyverse)
library(SuperLearner)

#' Random fold assignments
#' @param n Sample size
#' @param K Number of folds
create_folds <- function(n, K = sim_config$K) {
  sample(rep(seq_len(K), length.out = n))
}

#' Fit nuisance functions with the double cross-fitting rotation
#' @param data Full dataset
#' @param X_names Names of covariate columns
#' @param K Number of folds (>= 3)
#' @param sl_lib Super Learner library
#' @return List with data + predictions, folds, and the rotation used
#'
#' Rotation: models trained in fold k predict the propensity score in fold
#' (k mod K) + 1 and the outcome in fold ((k + 1) mod K) + 1, so the two
#' nuisance predictions for any observation come from different training folds.
fit_dbl_cross_fit <- function(data, X_names, K = sim_config$K, sl_lib = sim_config$sl_lib) {
  n <- nrow(data)
  if (K < 3) stop("K must be >= 3 for double cross-fitting")
  folds <- create_folds(n, K)

  rotation <- lapply(seq_len(K), function(k) {
    list(train = k, ps_pred = (k %% K) + 1, outcome_pred = ((k + 1) %% K) + 1)
  })

  # One pair of nuisance models per fold, trained on that fold only
  models <- lapply(seq_len(K), function(k) {
    fit_nuisance(data[folds == k, ], X_names, sl_lib)
  })

  ps_hat <- numeric(n)
  mu0_hat <- numeric(n)
  mu1_hat <- numeric(n)
  for (r in rotation) {
    ps_idx <- folds == r$ps_pred
    ps_hat[ps_idx] <- predict_ps(models[[r$train]], data[ps_idx, ], X_names)

    out_idx <- folds == r$outcome_pred
    mu <- predict_outcome(models[[r$train]], data[out_idx, ], X_names)
    mu0_hat[out_idx] <- mu$mu0
    mu1_hat[out_idx] <- mu$mu1
  }
  ps_hat <- truncate_ps(ps_hat)

  list(
    data = add_predictions(data, ps_hat, mu0_hat, mu1_hat),
    folds = folds,
    K = K,
    rotation = rotation,
    method = "dbl_cross_fit"
  )
}

#' Estimate the ATE once on the full data
#' @param fit_obj Output from fit_dbl_cross_fit
#' @param estimator Function: estimate_aipw or estimate_tmle
estimate_dbl_cross_fit <- function(fit_obj, estimator) {
  est <- estimator(fit_obj$data)
  list(
    ate = est$ate,
    se = est$se,
    n_est = nrow(fit_obj$data),
    method = "dbl_cross_fit"
  )
}
