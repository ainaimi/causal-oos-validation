# run_sim_local.R
# Local simulation script called by the Makefile
# Usage: Rscript code/run_sim_local.R [n_sim] [n_obs] [n_cores] [seed]

source("code/config.R")

args <- commandArgs(trailingOnly = TRUE)
n_sim   <- if (length(args) >= 1) as.integer(args[1]) else 100
n       <- if (length(args) >= 2) as.integer(args[2]) else sim_config$n
n_cores <- if (length(args) >= 3) as.integer(args[3]) else 4
seed    <- if (length(args) >= 4) as.integer(args[4]) else 12345

cat("=== Out-of-Sample Validation Simulation ===\n")
cat("n_sim:", n_sim, "\n")
cat("n:", n, "\n")
cat("n_cores:", n_cores, "\n")
cat("seed:", seed, "\n")
cat("arms:", paste(sim_config$methods, collapse = ", "), "\n")
cat("SL library:", paste(sim_config$sl_lib, collapse = ", "), "\n\n")

library(tidyverse)
library(SuperLearner)
library(furrr)
library(progressr)

source("code/data_gen.R")
source("code/nuisance.R")
source("code/sample_split.R")
source("code/cross_fit.R")
source("code/dbl_cross_fit.R")
source("code/est_fun.R")
source("code/sim_fun.R")

results <- run_simulation(
  n_sim = n_sim,
  n = n,
  ate = sim_config$ate,
  K = sim_config$K,
  sl_lib = sim_config$sl_lib,
  methods = sim_config$methods,
  seed = seed,
  n_cores = n_cores
)

saveRDS(results, "output/sim_results.rds")
cat("\nSaved results to output/sim_results.rds\n")

cat("\n=== Summary ===\n")
summary <- summarize_simulation(results)
print(summary, width = Inf)
write_csv(summary, "output/sim_summary.csv")
