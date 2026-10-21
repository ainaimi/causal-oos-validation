# run_sim_cluster.R
# Cluster script: runs one chunk of the simulation per SLURM array task
# Usage: Rscript code/run_sim_cluster.R <task_id> [n_sim_per_task] [n_obs] [seed]

# Library path on the cluster
userLib <- "~/R/R_LIBS_USER"
.libPaths(userLib)

source("code/config.R")

args <- commandArgs(trailingOnly = TRUE)
task_id        <- as.integer(args[1])
n_sim_per_task <- if (length(args) >= 2) as.integer(args[2]) else 100
n              <- if (length(args) >= 3) as.integer(args[3]) else sim_config$n
seed_base      <- if (length(args) >= 4) as.integer(args[4]) else 12345
n_cores        <- 20  # match ntasks-per-node in batch_subm.sh

# Task-specific seed for reproducibility
seed <- seed_base + (task_id - 1) * n_sim_per_task

cat("Starting task ID:", task_id, "\n")
cat("n_sim_per_task:", n_sim_per_task, "\n")
cat("n:", n, "\n")
cat("seed:", seed, "\n")
cat("arms:", paste(sim_config$methods, collapse = ", "), "\n")
cat("SL library:", paste(sim_config$sl_lib, collapse = ", "), "\n")
cat("Library paths:", paste(.libPaths(), collapse = ", "), "\n")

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

cat("Running", n_sim_per_task, "simulations with seed", seed, "\n")
cat("Using", n_cores, "cores\n")

plan(multicore, workers = n_cores)

data_params <- list(n = n, ate = sim_config$ate)

results <- future_map_dfr(seq_len(n_sim_per_task), function(i) {
  iter_global <- (task_id - 1) * n_sim_per_task + i
  tryCatch(
    run_single_sim(iter_global, data_params, sim_config$K, sim_config$sl_lib, sim_config$methods),
    error = function(e) {
      warning(paste("Iteration", iter_global, "failed:", e$message))
      NULL
    }
  )
}, .options = furrr_options(seed = seed))

plan(sequential)

output_file <- paste0("output/sim_results_", task_id, ".rds")
saveRDS(results, output_file)

cat("Saved results to", output_file, "\n")
cat("Task", task_id, "complete.\n")
