# sample_split.R
# Sample splitting: the one-shot baseline.
# Randomly split the data in two. Fit the propensity score and outcome models
# on the training part, predict both in the estimation part, and estimate the
# ATE and its SE in the estimation part only. There is no swap, so only
# n * (1 - prop_train) observations enter the estimate.

library(tidyverse)
library(SuperLearner)

#' Fit nuisance functions on one part of the data and predict on the other
#' @param data Full dataset
#' @param X_names Names of covariate columns
#' @param sl_lib Super Learner library
#' @param prop_train Proportion of the data used to fit the nuisance models
#' @return List with estimation-part data + predictions and the split indices
fit_sample_split <- function(data, X_names, sl_lib = sim_config$sl_lib,
                             prop_train = 0.5) {
  n <- nrow(data)
  train_idx <- sort(sample.int(n, size = floor(n * prop_train)))
  est_idx <- setdiff(seq_len(n), train_idx)

  train_data <- data[train_idx, ]
  est_data <- data[est_idx, ]

  fits <- fit_nuisance(train_data, X_names, sl_lib)
  ps_hat <- truncate_ps(predict_ps(fits, est_data, X_names))
  mu <- predict_outcome(fits, est_data, X_names)

  list(
    data = add_predictions(est_data, ps_hat, mu$mu0, mu$mu1),
    train_idx = train_idx,
    est_idx = est_idx,
    method = "sample_split"
  )
}

#' Estimate the ATE in the estimation part only
#' @param fit_obj Output from fit_sample_split
#' @param estimator Function: estimate_aipw or estimate_tmle
#' @return List with ATE estimate, SE, and number of observations used
estimate_sample_split <- function(fit_obj, estimator) {
  est <- estimator(fit_obj$data)
  list(
    ate = est$ate,
    se = est$se,
    n_est = nrow(fit_obj$data),
    method = "sample_split"
  )
}
