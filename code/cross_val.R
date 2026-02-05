# cross_val.R
# Cross-validation: CV.SuperLearner for nuisance, out-of-fold predictions, estimate on full data

library(tidyverse)
library(SuperLearner)

# SuperLearner library
sl_lib <- c("SL.glm", "SL.glmnet", "SL.ranger", "SL.xgboost", "SL.nnet")

#' Fit nuisance functions and cache predictions (cross-validation)
#' @param data Full dataset
#' @param X_names Names of covariate columns
#' @param K Number of folds
#' @param sl_lib SuperLearner library
#' @return List with data + predictions
fit_cross_val <- function(data, X_names, K = 3, sl_lib = sl_lib) {
  n <- nrow(data)
  X <- as.data.frame(data[, X_names])

  # Create shared folds for PS and outcome
  num.folds <- K 
  folds <- sort(seq(n) %% num.folds) + 1
  fold_dat <- tibble(id = 1:n, folds) 
  fold_index <- split(fold_dat$id, fold_dat$folds)

  # Fit CV.SuperLearner for propensity score
  ps_cv <- CV.SuperLearner(
    Y = data$A,
    X = X,
    family = binomial(),
    SL.library = sl_lib,
    cvControl = list(V = num.folds, validRows = fold_index),
    saveAll = FALSE
  )
  ps_hat <- ps_cv$SL.predict
  ps_hat <- pmax(pmin(ps_hat, 0.99), 0.01)

  # Fit CV.SuperLearner for outcome (need saveAll for counterfactual preds)
  X_with_A <- as.data.frame(cbind(X, A = data$A))
  outcome_cv <- CV.SuperLearner(
    Y = data$Y,
    X = X_with_A,
    family = gaussian(),
    SL.library = sl_lib,
    cvControl = list(V = num.folds, validRows = fold_index), 
    control = list(saveCVFitLibrary = T),
    saveAll = TRUE
  )

  # Get mu0_hat and mu1_hat from fold-specific models
  ## ## outcome model predictions under the OBSERVED exposure from the outcome model
  mu_hat <- as.matrix(outcome_cv$SL.predict)
  
  ## ## outcome model predictions that would be observed if exposure was set to 1
  mu_hat1 <- NULL 
  for(i in 1:num.folds){
    mu_hat1 <- rbind(mu_hat1, predict(outcome_cv$AllSL[[i]], newdata = base::transform(
      X_with_A[fold_index[[i]],], A = 1),
      onlySL=T)$pred)
  }
  
  ## ## outcome model predictions that would be observed if exposure was set to 0
  mu_hat0 <- NULL 
  for(i in 1:num.folds){
    mu_hat0 <- rbind(mu_hat0, predict(outcome_cv$AllSL[[i]], newdata = base::transform(
      X_with_A[fold_index[[i]],], A = 0),
      onlySL=T)$pred)
  }

  # Combine predictions with data
  data_with_preds <- data %>%
    mutate(
      ps_hat = ps_hat,
      mu0_hat = mu_hat0,
      mu1_hat = mu_hat1,
      mu_hat = mu_hat
    )

  list(
    data = data_with_preds,
    folds = folds,
    K = K,
    method = "cross_val"
  )
}

#' Estimate ATE using cross-validation predictions (full data)
#' @param fit_obj Output from fit_cross_val
#' @param estimator Function: estimate_aipw or estimate_tmle
#' @return List with ATE estimate
estimate_cross_val <- function(fit_obj, estimator) {
  est <- estimator(fit_obj$data)

  list(
    ate = est$ate,
    se = est$se,
    method = "cross_val",
    estimator = deparse(substitute(estimator))
  )
}
