# config.R
# Single source of truth for simulation parameters and method labels.
# The run scripts accept command-line overrides for n_sim, n, cores, and seed only.

sim_config <- list(
  n         = 900,                                   # sample size (keep divisible by K)
  ate       = 2.0,                                   # true average treatment effect
  K         = 3,                                     # folds for cross-fitting and double cross-fitting
  sl_lib    = c("SL.glm", "SL.glmnet", "SL.ranger"), # Super Learner library, used by every arm
  ps_bounds = c(0.01, 0.99),                         # propensity score truncation
  methods   = c("sample_split", "cross_fit", "dbl_cross_fit")  # arms to run (cross_fit also yields cross_fit_fw)
)

# Display labels and ordering for tables and figures
method_labels <- c(
  sample_split  = "Sample splitting",
  cross_fit     = "Cross-fitting (pooled)",
  cross_fit_fw  = "Cross-fitting (fold-wise)",
  dbl_cross_fit = "Double cross-fitting"
)
