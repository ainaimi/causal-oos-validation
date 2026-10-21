# sim_fun.R
# Simulation wrapper: run iterations across the validation arms and estimators.
# Arms: sample_split, cross_fit (which also yields cross_fit_fw), dbl_cross_fit.
# Dependencies are sourced by the run scripts:
#   config.R, data_gen.R, nuisance.R, sample_split.R, cross_fit.R,
#   dbl_cross_fit.R, est_fun.R

library(tidyverse)
library(furrr)
library(progressr)

#' One row of results
result_row <- function(est, method, estimator, fit_time) {
  tibble(
    method = method, estimator = estimator,
    ate = est$ate, se = est$se, n_est = est$n_est,
    fit_time = unname(fit_time)
  )
}

#' Run a single simulation iteration
#' @param iter Iteration number
#' @param data_params List of data generation parameters (n, ate)
#' @param K Number of folds
#' @param sl_lib Super Learner library
#' @param methods Arms to run
#' @return Data frame with one row per arm x estimator
run_single_sim <- function(iter, data_params, K = sim_config$K,
                           sl_lib = sim_config$sl_lib,
                           methods = sim_config$methods) {

  # Generate data (RNG controlled by furrr)
  sim <- generate_data(data_params)
  dat <- sim$data
  true_ate <- sim$true_ate
  X_names <- paste0("X", 1:10)

  rows <- list()

  # Sample splitting: nuisance on one half, estimate on the other half
  if ("sample_split" %in% methods) {
    t_ss <- system.time({ fit_ss <- fit_sample_split(dat, X_names, sl_lib = sl_lib) })["elapsed"]
    rows$ss <- bind_rows(
      result_row(estimate_sample_split(fit_ss, estimate_aipw), "sample_split", "AIPW", t_ss),
      result_row(estimate_sample_split(fit_ss, estimate_tmle), "sample_split", "TMLE", t_ss)
    )
  }

  # Cross-fitting: one fit, two aggregations (pooled and fold-wise)
  if ("cross_fit" %in% methods) {
    t_cf <- system.time({ fit_cf <- fit_cross_fit(dat, X_names, K = K, sl_lib = sl_lib) })["elapsed"]
    rows$cf <- bind_rows(
      result_row(estimate_cross_fit(fit_cf, estimate_aipw),    "cross_fit",    "AIPW", t_cf),
      result_row(estimate_cross_fit(fit_cf, estimate_tmle),    "cross_fit",    "TMLE", t_cf),
      result_row(estimate_cross_fit_fw(fit_cf, estimate_aipw), "cross_fit_fw", "AIPW", t_cf),
      result_row(estimate_cross_fit_fw(fit_cf, estimate_tmle), "cross_fit_fw", "TMLE", t_cf)
    )
  }

  # Double cross-fitting
  if ("dbl_cross_fit" %in% methods) {
    t_dcf <- system.time({ fit_dcf <- fit_dbl_cross_fit(dat, X_names, K = K, sl_lib = sl_lib) })["elapsed"]
    rows$dcf <- bind_rows(
      result_row(estimate_dbl_cross_fit(fit_dcf, estimate_aipw), "dbl_cross_fit", "AIPW", t_dcf),
      result_row(estimate_dbl_cross_fit(fit_dcf, estimate_tmle), "dbl_cross_fit", "TMLE", t_dcf)
    )
  }

  bind_rows(rows) %>%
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
#' @param sl_lib Super Learner library
#' @param methods Arms to run
#' @param seed Master seed
#' @param n_cores Number of cores (default: all available - 1)
#' @return Data frame with all simulation results
run_simulation <- function(n_sim = 100,
                           n = sim_config$n,
                           ate = sim_config$ate,
                           K = sim_config$K,
                           sl_lib = sim_config$sl_lib,
                           methods = sim_config$methods,
                           seed = 12345,
                           n_cores = NULL) {

  # multicore does not work in RStudio; multisession does
  if (is.null(n_cores)) {
    n_cores <- max(1, parallel::detectCores() - 1)
  }
  plan(multisession, workers = n_cores)
  on.exit(plan(sequential), add = TRUE)

  handlers(global = TRUE)
  handlers("cli")

  data_params <- list(n = n, ate = ate)

  with_progress({
    p <- progressor(steps = n_sim)

    # furrr_options(seed = seed) gives reproducible parallel RNG
    results <- future_map_dfr(seq_len(n_sim), function(i) {
      p()
      tryCatch(
        run_single_sim(i, data_params, K, sl_lib, methods),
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
#' @return Summary table with bias, RMSE, coverage, etc., one row per arm x estimator
summarize_simulation <- function(results) {
  results %>%
    group_by(method, estimator) %>%
    summarize(
      n_sim = n(),
      true_ate = first(true_ate),
      n_est = first(n_est),
      mean_ate = mean(ate),
      bias = mean(ate - true_ate),
      sd_ate = sd(ate),
      rmse = sqrt(mean((ate - true_ate)^2)),
      mean_se = mean(se),
      se_ratio = mean(se) / sd(ate),
      coverage_95 = mean(abs(ate - true_ate) <= 1.96 * se),
      median_fit_time = median(fit_time),
      total_fit_time = sum(fit_time),
      .groups = "drop"
    ) %>%
    mutate(method = factor(method, levels = names(method_labels))) %>%
    arrange(method, estimator) %>%
    mutate(method = as.character(method))
}
