# tab_gen.R
# Build the manuscript results table (booktabs tabular) and the numeric macros
# used in the Results text from the simulation summary.
# Usage: Rscript code/tab_gen.R [summary_csv] [out_dir]
#   defaults: output/sim_summary.csv, manuscript/
# Writes: <out_dir>/tab_results.tex and <out_dir>/results_macros.tex

suppressPackageStartupMessages(library(tidyverse))
source("code/config.R")

args <- commandArgs(trailingOnly = TRUE)
summary_csv <- if (length(args) >= 1) args[1] else "output/sim_summary.csv"
out_dir     <- if (length(args) >= 2) args[2] else "manuscript"

summ <- read_csv(summary_csv, show_col_types = FALSE) %>%
  mutate(method = factor(method, levels = names(method_labels)),
         method_label = unname(method_labels[as.character(method)])) %>%
  arrange(method, estimator)

fmt <- function(x, d) paste0("$", formatC(x, format = "f", digits = d), "$")

# ---- Table ------------------------------------------------------------------
rows <- summ %>%
  mutate(first = !duplicated(method_label),
         row = sprintf("%s & %s & %d & %s & %s & %s & %s & %s & %s & %s \\\\",
                       ifelse(first, method_label, ""), estimator, n_est,
                       fmt(bias, 4), fmt(sd_ate, 4), fmt(rmse, 4), fmt(mean_se, 4),
                       fmt(se_ratio, 3), fmt(100 * coverage_95, 1), fmt(median_fit_time, 1)),
         row = ifelse(first & row_number() > 1, paste0("\\addlinespace\n", row), row)) %>%
  pull(row)

tab <- c(
  "\\begin{tabular}{llrrrrrrrr}",
  "\\toprule",
  "Procedure & Estimator & $n$ in estimate & Bias & SD & RMSE & Mean SE & SE ratio & Coverage (\\%) & Fit time (s) \\\\",
  "\\midrule",
  rows,
  "\\bottomrule",
  "\\end{tabular}"
)
writeLines(tab, file.path(out_dir, "tab_results.tex"))

# ---- Macros for the Results text -------------------------------------------
g <- function(m, e, col) summ %>% filter(method == m, estimator == e) %>% pull({{ col }})
pct_over <- function(a, b) round(100 * (a / b - 1))
mac <- function(name, value) sprintf("\\newcommand{\\%s}{%s}", name, value)

macros <- c(
  mac("resNsim",              format(summ$n_sim[1], big.mark = ",")),
  mac("resMaxAbsBias",        sprintf("%.3f", max(abs(summ$bias)))),
  mac("resSdMin",             sprintf("%.3f", min(summ$sd_ate))),
  mac("resSdMax",             sprintf("%.3f", max(summ$sd_ate))),
  mac("resSeRatioMin",        sprintf("%.2f", min(summ$se_ratio))),
  mac("resSeRatioMax",        sprintf("%.2f", max(summ$se_ratio))),
  mac("resCovMin",            sprintf("%.1f", 100 * min(summ$coverage_95))),
  mac("resCovMax",            sprintf("%.1f", 100 * max(summ$coverage_95))),
  mac("resSsRmseAipw",        sprintf("%.3f", g("sample_split", "AIPW", rmse))),
  mac("resSsPctOverCf",       pct_over(g("sample_split", "AIPW", rmse), g("cross_fit", "AIPW", rmse))),
  mac("resSsNest",            g("sample_split", "AIPW", n_est)),
  mac("resDcfPctOverCfAipw",  pct_over(g("dbl_cross_fit", "AIPW", rmse), g("cross_fit", "AIPW", rmse))),
  mac("resDcfPctOverCfTmle",  pct_over(g("dbl_cross_fit", "TMLE", rmse), g("cross_fit", "TMLE", rmse))),
  mac("resDcfSeRatioAipw",  sprintf("%.2f", g("dbl_cross_fit", "AIPW", se_ratio))),
  mac("resDcfTimePct",        round(100 * g("dbl_cross_fit", "AIPW", median_fit_time) /
                                   g("cross_fit", "AIPW", median_fit_time))),
  mac("resCfTmleRmseDiff",    sprintf("%.4f", abs(g("cross_fit", "TMLE", rmse) - g("cross_fit_fw", "TMLE", rmse))))
)
writeLines(macros, file.path(out_dir, "results_macros.tex"))

cat("Wrote", file.path(out_dir, "tab_results.tex"), "and", file.path(out_dir, "results_macros.tex"), "\n")
print(as.data.frame(summ %>% select(method, estimator, n_est, bias, sd_ate, rmse, se_ratio, coverage_95, median_fit_time)))
