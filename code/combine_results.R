# combine_results.R
# Combine results from cluster array jobs

library(tidyverse)
source("code/sim_fun.R")

# Find all result files
result_files <- list.files("output", pattern = "sim_results_[0-9]+\\.rds", full.names = TRUE)
cat("Found", length(result_files), "result files\n")

# Combine
results <- map_dfr(result_files, readRDS)
cat("Total iterations:", n_distinct(results$iter), "\n")

# Save combined
saveRDS(results, "output/sim_results_combined.rds")

# Summarize
summary <- summarize_simulation(results)
print(summary)

# Save summary
write_csv(summary, "output/sim_summary.csv")
