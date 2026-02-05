# data_gen.R
# Data generation for out-of-sample validation simulation study

library(tidyverse)

# Default parameters
default_params <- list(
  n = 1100,
  ate = 2.0,
  outcome_noise_sd = 1.0
)

#' Generate confounders
#' @param n Sample size
#' @return Data frame with 10 confounders (X1-X10)
generate_confounders <- function(n) {
  tibble(
    # Binary confounders (3)
    X1 = rbinom(n, 1, 0.5),
    X2 = rbinom(n, 1, 0.3),
    X3 = rbinom(n, 1, 0.6),
    # Normal confounders (3)
    X4 = rnorm(n, mean = 0, sd = 1),
    X5 = rnorm(n, mean = 0, sd = 1.5),
    X6 = rnorm(n, mean = 0, sd = 0.5),
    # Uniform confounders (2)
    X7 = runif(n, min = -2, max = 2),
    X8 = runif(n, min = 0, max = 5),
    # Gamma confounder (1) - right-skewed
    X9 = rgamma(n, shape = 2, rate = 1),
    # Beta confounder (1) - bounded [0,1]
    X10 = rbeta(n, shape1 = 2, shape2 = 5)
  )
}

#' Compute propensity score (true)
#' @param X Data frame of confounders
#' @return Vector of propensity scores
compute_propensity <- function(X) {
  lp <- with(X,
    -0.5 + 0.3*X1 - 0.4*X2 + 0.2*X3 +
    0.3*X4 - 0.2*X5 + 0.4*X6 +
    0.1*X7 - 0.15*X8 + 0.2*X9 - 0.5*X10
  )
  plogis(lp)
}

#' Compute potential outcomes
#' @param X Data frame of confounders
#' @param ate True average treatment effect
#' @param noise_sd SD of outcome noise
#' @return List with Y0, Y1
compute_potential_outcomes <- function(X, ate, noise_sd) {
  n <- nrow(X)
  mu0 <- with(X,
    1 + 0.5*X1 + 0.8*X2 - 0.3*X3 +
    0.6*X4 + 0.4*X5 - 0.5*X6 +
    0.3*X7 + 0.2*X8 - 0.4*X9 + 1.2*X10 +
    0.2*X1*X4 - 0.3*X2*X5  # interactions
  )
  noise <- rnorm(n, 0, noise_sd)
  list(
    Y0 = mu0 + noise,
    Y1 = mu0 + ate + noise
  )
}

#' Generate simulated dataset
#' @param params List of parameters (n, ate, outcome_noise_sd)
#' @return List with data frame and true ATE
generate_data <- function(params = list()) {
  # Merge with defaults
  p <- modifyList(default_params, params)

  # Generate confounders
  X <- generate_confounders(p$n)

  # Generate treatment
  ps <- compute_propensity(X)
  A <- rbinom(p$n, 1, ps)

  # Generate outcomes
  po <- compute_potential_outcomes(X, p$ate, p$outcome_noise_sd)
  Y <- ifelse(A == 1, po$Y1, po$Y0)

  # Assemble dataset
  dat <- X %>%
    mutate(
      A = A,
      Y = Y,
      ps_true = ps,
      Y0 = po$Y0,
      Y1 = po$Y1
    )

  list(
    data = dat,
    true_ate = p$ate,
    params = p
  )
}
