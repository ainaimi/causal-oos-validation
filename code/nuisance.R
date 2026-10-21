# nuisance.R
# Shared helpers: fit the propensity score and outcome Super Learners on a
# training set and predict them on new data. Every validation arm uses these,
# so all arms use identical learners.

library(tidyverse)
library(SuperLearner)

#' Fit propensity score and outcome Super Learners on a training set
#' @param train Training data with columns A, Y, and X_names
#' @param X_names Covariate names
#' @param sl_lib Super Learner library
#' @return List with ps_fit and outcome_fit
fit_nuisance <- function(train, X_names, sl_lib) {
  X_train <- as.data.frame(train[, X_names])
  ps_fit <- SuperLearner(
    Y = train$A, X = X_train,
    family = binomial(), SL.library = sl_lib
  )
  outcome_fit <- SuperLearner(
    Y = train$Y, X = as.data.frame(cbind(X_train, A = train$A)),
    family = gaussian(), SL.library = sl_lib
  )
  list(ps_fit = ps_fit, outcome_fit = outcome_fit)
}

#' Predict the propensity score on new data
predict_ps <- function(fits, newdata, X_names) {
  X_new <- as.data.frame(newdata[, X_names])
  predict(fits$ps_fit, X_new, onlySL = TRUE)$pred[, 1]
}

#' Predict the outcome regression under A = 0 and A = 1 on new data
predict_outcome <- function(fits, newdata, X_names) {
  X_new <- as.data.frame(newdata[, X_names])
  list(
    mu0 = predict(fits$outcome_fit, as.data.frame(cbind(X_new, A = 0)), onlySL = TRUE)$pred[, 1],
    mu1 = predict(fits$outcome_fit, as.data.frame(cbind(X_new, A = 1)), onlySL = TRUE)$pred[, 1]
  )
}

#' Truncate propensity scores
truncate_ps <- function(ps, bounds = sim_config$ps_bounds) {
  pmax(pmin(ps, bounds[2]), bounds[1])
}

#' Attach nuisance predictions to a data frame
add_predictions <- function(data, ps_hat, mu0_hat, mu1_hat) {
  data %>%
    mutate(
      ps_hat  = ps_hat,
      mu0_hat = mu0_hat,
      mu1_hat = mu1_hat,
      mu_hat  = ifelse(A == 1, mu1_hat, mu0_hat)
    )
}
