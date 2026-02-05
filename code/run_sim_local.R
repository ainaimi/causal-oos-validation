# run_sim_local.R
# Local simulation script called by Makefile

# Get arguments from command line
args <- commandArgs(trailingOnly = TRUE)

n_sim   <- if (length(args) >= 1) as.integer(args[1]) else 100
n       <- if (length(args) >= 2) as.integer(args[2]) else 1100
n_cores <- if (length(args) >= 3) as.integer(args[3]) else 4
seed    <- if (length(args) >= 4) as.integer(args[4]) else 12345

cat("=== Out-of-Sample Validation Simulation ===\n")
cat("n_sim:", n_sim, "\n")
cat("n:", n, "\n")
cat("n_cores:", n_cores, "\n")
cat("seed:", seed, "\n\n")

# Load dependencies
library(tidyverse)
library(SuperLearner)
library(furrr)
library(progressr)

# Source project files
source("code/data_gen.R")
source("code/sample_split.R")
source("code/cross_val.R")
source("code/cross_fit.R")
source("code/est_fun.R")
source("code/sim_fun.R")

# Run simulation
sl_lib <- c("SL.glm", "SL.glmnet", "SL.ranger")

results <- run_simulation(
  n_sim = n_sim,
  n = n,
  ate = 2.0,
  K = 3,
  sl_lib = sl_lib,
  seed = seed,
  n_cores = n_cores
)

# Save results
saveRDS(results, "output/sim_results.rds")
cat("\nSaved results to output/sim_results.rds\n")

# Print summary
cat("\n=== Summary ===\n")
summary <- summarize_simulation(results)
print(summary)
write_csv(summary, "output/sim_summary.csv")
