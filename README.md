# Out-of-Sample Validation for Causal Effect Estimators

Simulation study comparing **sample splitting**, **cross-fitting**, and **double cross-fitting** for doubly robust estimation of the average treatment effect (ATE) when nuisance functions are estimated with machine learning (Super Learner).

Ashley I. Naimi (Emory University) and Paul N. Zivich (UNC Chapel Hill).

## Vocabulary

Terminology follows Chernozhukov et al. (2018), Kennedy (2022), and Newey & Robins (2018). Every procedure fits nuisance models on some observations and predicts on others. They differ in what the held-out predictions are for and in which dependence they break.

| Arm | Code label | Procedure | Obs. in estimate | Training size per model |
|---|---|---|---|---|
| Sample splitting | `sample_split` | Split in two. Fit propensity score and outcome models on part 1, predict in part 2, estimate the ATE and SE in part 2. No swap. | n/2 | n/2 |
| Cross-fitting (pooled) | `cross_fit` | K folds. For each fold, fit both models on the other K - 1 folds (same folds for both) and predict into the held-out fold. Stack the predictions and estimate once on all n (DML2). | n | n(K-1)/K |
| Cross-fitting (fold-wise) | `cross_fit_fw` | Same fit as above. Estimate the ATE and SE within each fold and average (DML1). | n | n(K-1)/K |
| Double cross-fitting | `dbl_cross_fit` | K >= 3 folds. For each estimation fold, the propensity score and outcome models are fit on *different* folds, both disjoint from the estimation fold. Stack and estimate once on all n. | n | n/K |

**Cross-validation** is not an arm. It uses the same folds as cross-fitting but compares the held-out *observed outcomes* with the predictions to produce a loss for selecting or weighting learners. In cross-fitting the held-out outcomes play no role; the predictions feed the ATE estimator. Super Learner cross-validates internally inside every training fold.

Before Feb 6, 2026 the project used different labels: "cross-validation" meant cross-fitting, "cross-fitting" meant double cross-fitting, and "sample splitting" was fold-wise cross-fitting. Results from the Feb 7, 2026 cluster run under the old labels are in `output/archive/2026-02-07_three-arm-run/`.

## Estimators and nuisance models

- **AIPW** and **TMLE**, both computed from the same cached nuisance predictions within each arm.
- Nuisance models: Super Learner with `SL.glm`, `SL.glmnet`, `SL.ranger`. All parameters are set in `code/config.R`.
- Data: n = 900, binary treatment, continuous outcome, 10 confounders, true ATE = 2.

## Project Structure

```
code/
  config.R           # Simulation parameters and method labels (single source of truth)
  data_gen.R         # Simulate data
  nuisance.R         # Shared Super Learner fit/predict helpers used by every arm
  sample_split.R     # Sample splitting (one-shot baseline)
  cross_fit.R        # Cross-fitting: pooled and fold-wise aggregation from one fit
  dbl_cross_fit.R    # Double cross-fitting
  est_fun.R          # AIPW and TMLE estimators
  sim_fun.R          # Simulation wrapper (parallel, progress bar)
  run_sim_local.R    # Local run script
  run_sim_cluster.R  # Cluster run script
  combine_results.R  # Combine cluster array results
  batch_subm.sh      # SLURM batch submission
output/              # Simulation results (.rds, .csv); output/archive/ holds earlier runs
figures/             # Generated figures
report/              # Quarto reports
Makefile             # Build automation
```

## Usage

### Laptop

```bash
# Run simulation locally (defaults: N_SIM=100, N_OBS=900, N_CORES=4)
make run-local

# Override defaults
make run-local N_SIM=500 N_CORES=8
```

### Cluster (SLURM)

```bash
# Submit array job (6 tasks); N_SIM is the number of iterations per task
make run-cluster N_SIM=500

# After jobs complete, combine results
make combine
```

### Available Make Targets

```bash
make help          # Show all targets
make run-local     # Run simulation locally
make run-cluster   # Submit SLURM batch job
make combine       # Combine cluster array results
make figures       # Generate figures (planned)
make tables        # Results table + in-text numbers for the manuscript (code/tab_gen.R)
make manuscript    # Build the LaTeX manuscript in manuscript/ (runs tables first)
make report        # Render report (planned)
make clean         # Remove outputs
```

## Requirements

```r
install.packages(c(
  "tidyverse",
  "SuperLearner",
  "furrr",
  "progressr",
  "ranger",
  "glmnet"
))
```

## References

- Chernozhukov V, Chetverikov D, Demirer M, Duflo E, Hansen C, Newey W, Robins J. Double/debiased machine learning for treatment and structural parameters. *Econometrics Journal*. 2018;21(1):C1-C68.
- Newey WK, Robins JM. Cross-fitting and fast remainder rates for semiparametric estimation. arXiv:1801.09138. 2018.
- Zivich PN, Breskin A. Machine learning for causal inference: on the use of cross-fit estimators. *Epidemiology*. 2021;32(3):393-401. [PMID: 33591058](https://pubmed.ncbi.nlm.nih.gov/33591058/)
- Kennedy EH. Semiparametric doubly robust targeted double machine learning: a review. arXiv:2203.06469. 2022.
- McClean A, Balakrishnan S, Kennedy EH, Wasserman L. Double cross-fit doubly robust estimators: beyond series regression. arXiv:2403.15175. 2024.
