# sim_fun.R
# Simulation wrapper: run multiple iterations across all methods and estimators

library(tidyverse)
library(furrr)
library(progressr)

# Source dependencies
# source("code/data_gen.R")
# source("code/sample_split.R")
# source("code/cross_val.R")
# source("code/cross_fit.R")
# source("code/est_fun.R")

#' Run a single simulation iteration
#' @param iter Iteration number
#' @param data_params List of data generation parameters
#' @param K Number of folds
#' @param sl_lib SuperLearner library
#' @return Data frame with results for all methods/estimators
run_single_sim <- function(iter, data_params, K = 3, sl_lib) {

  # Generate data (RNG controlled by furrr)
  sim <- generate_data(data_params)
  dat <- sim$data
  true_ate <- sim$true_ate
  X_names <- paste0("X", 1:10)

  # Fit nuisance for each method with timing
  time_ss <- system.time({ fit_ss <- fit_sample_split(dat, X_names, K = K, sl_lib = sl_lib) })["elapsed"]
  time_cv <- system.time({ fit_cv <- fit_cross_val(dat, X_names, K = K, sl_lib = sl_lib) })["elapsed"]
  time_cf <- system.time({ fit_cf <- fit_cross_fit(dat, X_names, K = K, sl_lib = sl_lib) })["elapsed"]

  # Estimate with both AIPW and TMLE for each method
  results <- bind_rows(
    # Sample splitting
    {
      est <- estimate_sample_split(fit_ss, estimate_aipw)
      tibble(method = "sample_split", estimator = "AIPW",
             ate = est$ate, se = est$se, fit_time = time_ss)
    },
    {
      est <- estimate_sample_split(fit_ss, estimate_tmle)
      tibble(method = "sample_split", estimator = "TMLE",
             ate = est$ate, se = est$se, fit_time = time_ss)
    },
    # Cross-validation
    {
      est <- estimate_cross_val(fit_cv, estimate_aipw)
      tibble(method = "cross_val", estimator = "AIPW",
             ate = est$ate, se = est$se, fit_time = time_cv)
    },
    {
      est <- estimate_cross_val(fit_cv, estimate_tmle)
      tibble(method = "cross_val", estimator = "TMLE",
             ate = est$ate, se = est$se, fit_time = time_cv)
    },
    # Cross-fitting
    {
      est <- estimate_cross_fit(fit_cf, estimate_aipw)
      tibble(method = "cross_fit", estimator = "AIPW",
             ate = est$ate, se = est$se, fit_time = time_cf)
    },
    {
      est <- estimate_cross_fit(fit_cf, estimate_tmle)
      tibble(method = "cross_fit", estimator = "TMLE",
             ate = est$ate, se = est$se, fit_time = time_cf)
    }
  )

  results %>%
    mutate(
      iter = iter,
      true_ate = true_ate,
      n = data_params$n,
      K = K
    )
}

#' Run full simulation study (parallel with progress bar)
#' @param n_sim Number of simulation iterations
#' @param n Sample size
#' @param ate True ATE
#' @param K Number of folds
#' @param sl_lib SuperLearner library
#' @param seed Master seed
#' @param n_cores Number of cores (default: all available - 1)
#' @return Data frame with all simulation results
run_simulation <- function(n_sim = 100,
                           n = 1100,
                           ate = 2.0,
                           K = 3,
                           sl_lib = c("SL.glm", "SL.ranger"),
                           seed = 12345,
                           n_cores = NULL) {


  # Set up parallel processing
  # Note: multicore doesn't work in RStudio, use multisession instead
  if (is.null(n_cores)) {
    n_cores <- max(1, parallel::detectCores() - 1)
  }
  plan(multisession, workers = n_cores)
  on.exit(plan(sequential), add = TRUE)

  # Set up progress bar
  handlers(global = TRUE)
  handlers("cli")

  data_params <- list(n = n, ate = ate)

  with_progress({
    p <- progressor(steps = n_sim)

    # furrr_options(seed = seed) ensures reproducible parallel RNG
    results <- future_map_dfr(1:n_sim, function(i) {
      p()

      tryCatch(
        run_single_sim(i, data_params, K, sl_lib),
        error = function(e) {
          warning(paste("Iteration", i, "failed:", e$message))
          NULL
        }
      )
    }, .options = furrr_options(seed = seed))

    results
  })
}

#' Summarize simulation results
#' @param results Output from run_simulation
#' @return Summary table with bias, RMSE, coverage, etc.
summarize_simulation <- function(results) {
  results %>%
    group_by(method, estimator) %>%
    summarize(
      n_sim = n(),
      true_ate = first(true_ate),
      mean_ate = mean(ate),
      bias = mean(ate - true_ate),
      sd_ate = sd(ate),
      rmse = sqrt(mean((ate - true_ate)^2)),
      mean_se = mean(se),
      se_ratio = mean(se) / sd(ate),
      coverage_95 = mean(abs(ate - true_ate) <= 1.96 * se),
      mean_fit_time = mean(fit_time),
      total_fit_time = sum(fit_time),
      .groups = "drop"
    )
}
