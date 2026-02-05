# est_fun.R
# AIPW and TMLE estimators for ATE given data with nuisance predictions

library(tidyverse)

#' AIPW estimator for ATE
#' @param data Data frame with Y, A, ps_hat, mu0_hat, mu1_hat
#' @return List with ate, se, influence function values
estimate_aipw <- function(data) {
  Y <- data$Y
  A <- data$A
  ps <- data$ps_hat
  mu0 <- data$mu0_hat
  mu1 <- data$mu1_hat
  mu <- data$mu_hat
  n <- length(Y)

  # Influence function 
  psi <- ((2*A - 1)*(Y - mu))/((2*A - 1)*ps + (1 - A)) + (mu1 - mu0)

  ate <- mean(psi)
  se <- sd(psi) / sqrt(n)

  list(
    ate = ate,
    se = se,
    psi = psi,
    method = "AIPW"
  )
}

#' TMLE estimator for ATE
#' @param data Data frame with Y, A, ps_hat, mu0_hat, mu1_hat
#' @return List with ate, se, updated predictions
estimate_tmle <- function(data) {
  Y <- data$Y
  A <- data$A
  ps <- data$ps_hat
  mu0 <- data$mu0_hat
  mu1 <- data$mu1_hat
  n <- length(Y)

  # Scale Y to (0, 1) for logistic fluctuation
  Y_min <- min(Y)
  Y_max <- max(Y)
  Y_scaled <- (Y - Y_min) / (Y_max - Y_min)
  mu0_scaled <- (mu0 - Y_min) / (Y_max - Y_min)
  mu1_scaled <- (mu1 - Y_min) / (Y_max - Y_min)

  # Bound scaled predictions away from 0/1
  mu0_scaled <- pmax(pmin(mu0_scaled, 0.999), 0.001)
  mu1_scaled <- pmax(pmin(mu1_scaled, 0.999), 0.001)

  # Clever covariates
  H1 <- A / ps
  H0 <- (1 - A) / (1 - ps)
  H_A <- ifelse(A == 1, H1, -H0)

  # Initial prediction (scaled)
  mu_A_scaled <- ifelse(A == 1, mu1_scaled, mu0_scaled)

  # Targeting step: logistic regression with offset
  fit <- glm(Y_scaled ~ -1 + H_A, offset = qlogis(mu_A_scaled),
             family = quasibinomial())
  eps <- coef(fit)

  # Update predictions on logit scale, then back-transform
  mu1_star_scaled <- plogis(qlogis(mu1_scaled) + eps / ps)
  mu0_star_scaled <- plogis(qlogis(mu0_scaled) - eps / (1 - ps))

  # Back to original scale
  mu1_star <- mu1_star_scaled * (Y_max - Y_min) + Y_min
  mu0_star <- mu0_star_scaled * (Y_max - Y_min) + Y_min

  # ATE estimate
  ate <- mean(mu1_star - mu0_star)

  # Influence function for SE
  psi <- (mu1_star - mu0_star) +
    A * (Y - mu1_star) / ps -
    (1 - A) * (Y - mu0_star) / (1 - ps)

  se <- sd(psi) / sqrt(n)

  list(
    ate = ate,
    se = se,
    psi = psi,
    mu0_star = mu0_star,
    mu1_star = mu1_star,
    epsilon = eps,
    method = "TMLE"
  )
}
