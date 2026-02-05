# Out-of-Sample Validation for Causal Effect Estimators

Simulation study comparing out-of-sample validation methods for average treatment effect (ATE) estimation using doubly robust estimators.

## Methods

**Estimators:**
- AIPW (Augmented Inverse Probability Weighting)
- TMLE (Targeted Maximum Likelihood Estimation)

**Validation approaches:**
- **Sample splitting**: Train nuisance on K-1 folds, estimate ATE within held-out fold, average across folds
- **Cross-validation**: CV.SuperLearner for nuisance functions, estimate ATE on full data
- **Cross-fitting**: PS and outcome models trained on different folds (per Zivich & Breskin, 2021)

**Nuisance estimation:** SuperLearner ensemble

## Project Structure

```
code/
  data_gen.R       # Simulate data (binary treatment, continuous outcome, 10 confounders)
  sample_split.R   # Sample splitting validation
  cross_val.R      # Cross-validation validation
  cross_fit.R      # Cross-fitting validation (DML-style)
  est_fun.R        # AIPW and TMLE estimators
  sim_fun.R        # Simulation wrapper (parallel, progress bar)
data/              # Data files
output/            # Simulation results (.rds)
figures/           # Generated figures
report/            # Quarto/RMarkdown reports
slides/            # Presentations
sandbox/           # Testing area
```

## Usage

```r
source("code/data_gen.R")
source("code/sample_split.R")
source("code/cross_val.R")
source("code/cross_fit.R")
source("code/est_fun.R")
source("code/sim_fun.R")

# Run simulation (parallel)
results <- run_simulation(
  n_sim = 500,
  n = 1100,
  K = 3,
  sl_lib = c("SL.glm", "SL.glmnet", "SL.ranger"),
  seed = 12345,
  n_cores = 4
)

# Summarize
summarize_simulation(results)

# Save
saveRDS(results, "output/sim_results.rds")
```

## Requirements

```r
install.packages(c("tidyverse", "SuperLearner", "furrr", "progressr", "ranger", "glmnet", "xgboost", "nnet"))
```

## References

- Zivich PN, Breskin A. Machine learning for causal inference: on the use of cross-fit estimators. *Epidemiology*. 2021;32(3):393-401. [PMID: 33591058](https://pubmed.ncbi.nlm.nih.gov/33591058/)
