# combine_results.R
# Combine results from cluster array tasks and summarize

# Cluster library path, if present
userLib <- "~/R/R_LIBS_USER"
if (dir.exists(path.expand(userLib))) .libPaths(userLib)

library(tidyverse)
source("code/config.R")
source("code/sim_fun.R")

result_files <- list.files("output", pattern = "^sim_results_[0-9]+\\.rds$", full.names = TRUE)
cat("Found", length(result_files), "result files\n")

results <- map_dfr(result_files, readRDS)
cat("Total iterations:", n_distinct(results$iter), "\n")

saveRDS(results, "output/sim_results_combined.rds")

summary <- summarize_simulation(results) %>%
  mutate(method_label = unname(method_labels[method]), .after = method)
print(summary, width = Inf)

write_csv(summary, "output/sim_summary.csv")
