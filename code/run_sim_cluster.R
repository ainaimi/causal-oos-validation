# run_sim_cluster.R
# Cluster script: runs simulation chunk based on SLURM array task ID

# Get array task ID from command line
args <- commandArgs(trailingOnly = TRUE)
task_id <- as.integer(args[1])

cat("Starting task ID:", task_id, "\n")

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

# Simulation parameters
n_sim_per_task <- 10  # Each task runs 100 iterations
n <- 1100
ate <- 2.0
K <- 3
sl_lib <- c("SL.glm", "SL.glmnet", "SL.ranger")
n_cores <- 20  # Match ntasks-per-node

# Seed based on task ID for reproducibility
seed <- 12345 + (task_id - 1) * n_sim_per_task

cat("Running", n_sim_per_task, "simulations with seed", seed, "\n")
cat("Using", n_cores, "cores\n")

# Run simulation (no progress bar on cluster)
plan(multicore, workers = n_cores)

data_params <- list(n = n, ate = ate)

results <- future_map_dfr(1:n_sim_per_task, function(i) {
  iter_global <- (task_id - 1) * n_sim_per_task + i

  tryCatch(
    run_single_sim(iter_global, data_params, K, sl_lib),
    error = function(e) {
      warning(paste("Iteration", iter_global, "failed:", e$message))
      NULL
    }
  )
}, .options = furrr_options(seed = seed))

plan(sequential)

# Save results
output_file <- paste0("output/sim_results_", task_id, ".rds")
saveRDS(results, output_file)

cat("Saved results to", output_file, "\n")
cat("Task", task_id, "complete.\n")
