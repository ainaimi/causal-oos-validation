# Out-of-Sample Validation for Causal Effect Estimators

## Project Goal
Simulation study comparing **sample splitting**, **cross-fitting**, and **double cross-fitting** for doubly robust estimation of the average treatment effect (ATE) when nuisance functions are estimated with machine learning (Super Learner). Collaboration with Paul Zivich (UNC). Target journal: Statistics in Medicine.

## Estimators
- **AIPW**: Augmented Inverse Probability Weighting
- **TMLE**: Targeted Maximum Likelihood Estimation
- Both are computed from the same cached nuisance predictions within each arm.

## Nuisance Function Estimation
- Propensity score and outcome models estimated via **Super Learner** (`SuperLearner` R package)
- The library, K, n, ATE, truncation bounds, and the list of arms live in `code/config.R`. Do not define them elsewhere.

## Vocabulary (agreed with Paul Zivich, Feb 6, 2026)
Follows Chernozhukov et al. (2018), Kennedy (2022), and Newey & Robins (2018). All procedures fit nuisance models on some observations and predict on others. They differ in what the held-out predictions are for and in which dependence they break.

1. **Sample splitting** (`sample_split`), the one-shot baseline
   - Randomly split the data into two parts
   - Fit the propensity score and outcome models on part 1
   - Predict both nuisances in part 2; estimate the ATE and SE in part 2 only
   - No swap. Half the data never enters the estimate, so it is inefficient. This is what cross-fitting repairs.

2. **Cross-fitting** (`cross_fit`), also called single cross-fitting
   - Split into K folds (K >= 2; we use K = 3)
   - For each fold k, fit the propensity score and outcome models on the other K - 1 folds, using the same folds for both models, and predict into fold k
   - Every observation receives out-of-fold nuisance predictions; the estimator uses all n
   - Two aggregations from the same fit:
     - *pooled* (`cross_fit`): stack the out-of-fold predictions and estimate the ATE and SE once on the full data (DML2 in Chernozhukov et al.)
     - *fold-wise* (`cross_fit_fw`): estimate the ATE and SE within each fold and average (DML1)
   - With K = 2 this is the swap-and-average procedure of Chernozhukov et al.
   - The two nuisance models share training data, so their errors are correlated

3. **Double cross-fitting** (`dbl_cross_fit`)
   - Split into K >= 3 folds (we use K = 3)
   - For each estimation fold, the propensity score model and the outcome model are fit on *different* folds, each disjoint from the estimation fold. With K = 3: train both models in fold i, predict the propensity score in fold j and the outcome in fold k, and rotate over (i, j, k)
   - Stack the out-of-fold predictions; estimate the ATE and SE once on the full data
   - For any observation the two nuisance predictions are independent of each other and of the observation. Each model trains on n/3 rather than 2n/3.

**Cross-validation is not an arm.** It has the same fold mechanics as cross-fitting, but the held-out *observed outcomes* are compared with the predictions to produce a loss that selects or weights learners. In cross-fitting the held-out outcomes play no role; the predictions are inputs to the ATE estimator. Super Learner cross-validates internally inside every training fold. `CV.SuperLearner` is used in `cross_fit.R` only as a convenient way to obtain out-of-fold Super Learner predictions.

**Naming history.** Before Feb 6, 2026 the project called cross-fitting "cross-validation", called double cross-fitting "cross-fitting", and the arm called "sample splitting" was fold-wise cross-fitting (it included the swap). Results from the Feb 7, 2026 cluster run under the old labels are archived in `output/archive/2026-02-07_three-arm-run/` with a README that maps the labels.

## Project Structure
```
code/
  config.R           # Simulation parameters and method labels (single source of truth)
  data_gen.R         # Data generation (binary treatment, continuous outcome, 10 confounders)
  nuisance.R         # Shared Super Learner fit/predict helpers used by every arm
  sample_split.R     # Sample splitting (one-shot baseline)
  cross_fit.R        # Cross-fitting: pooled and fold-wise aggregation from one fit
  dbl_cross_fit.R    # Double cross-fitting
  est_fun.R          # AIPW and TMLE given data + nuisance predictions
  sim_fun.R          # Simulation wrapper (parallel, progress bar), summary function
  run_sim_local.R    # Local execution script
  run_sim_cluster.R  # Cluster execution script (SLURM array task)
  combine_results.R  # Combine cluster array results and summarize
  batch_subm.sh      # SLURM batch submission
  fig_gen.R          # Figure generation (planned)
  tab_gen.R          # Results table (tab_results.tex) and in-text numbers (results_macros.tex) for the manuscript
data/                # Data files
output/              # Simulation results (.rds, .csv); output/archive/ holds earlier runs
figures/             # Figures
report/              # Quarto report (planned)
manuscript/          # LaTeX manuscript (Ashley's SiM template), references.bib, generated tab_results.tex and results_macros.tex; not in git
misc/                # Correspondence and scratch material; not in git
_notes/              # Session summaries
slides/              # Presentation source
sandbox/             # Testing area
Makefile             # Build automation
```

## Technical Stack
- **Language**: R
- **Key packages**: `SuperLearner`, `tidyverse`, `furrr`, `progressr`
- **Build**: GNU Make
- **Manuscript**: LaTeX (`manuscript/2026_10_21-causal-oos-validation.tex`, natbib superscript citations, `vancouver.bst`, `references.bib`). Build with `make manuscript`, which runs `code/tab_gen.R` first so the results table and the numbers quoted in the text come from `output/sim_summary.csv`. Macros for in-text numbers are prefixed `\res` (e.g. `\resNsim`) to avoid clashes with mathabx.
- **Report**: Quarto (planned)

## Conventions
- Be succinct
- Use tidyverse style
- Functions should be modular and testable
- Simulation parameters are defined only in `code/config.R`
- Set seeds for reproducibility
- Use the agreed vocabulary above in code, comments, docs, figures, and the manuscript
