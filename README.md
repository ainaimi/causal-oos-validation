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
  data_gen.R         # Simulate data (binary treatment, continuous outcome, 10 confounders)
  sample_split.R     # Sample splitting validation
  cross_val.R        # Cross-validation validation
  cross_fit.R        # Cross-fitting validation
  est_fun.R          # AIPW and TMLE estimators
  sim_fun.R          # Simulation wrapper (parallel, progress bar)
  run_sim_local.R    # Local run script
  run_sim_cluster.R  # Cluster run script
  combine_results.R  # Combine cluster array results
  batch_subm.sh      # SLURM batch submission
data/                # Data files
output/              # Simulation results (.rds)
figures/             # Generated figures
report/              # Quarto reports
slides/              # Presentations
sandbox/             # Testing area
Makefile             # Build automation
```

## Usage

### Laptop

```bash
# Run simulation locally (defaults: N_SIM=100, N_OBS=900, N_CORES=4)
make run-local

# Override defaults
make run-local N_SIM=500 N_CORES=8

# Generate outputs
make figures
make tables
make report

# Full pipeline
make all
```

### Cluster (SLURM)

```bash
# Submit array job (6 tasks)
make run-cluster

# Check status
squeue -u $USER

# After jobs complete, combine results
make combine

# Generate outputs
make figures
make report
```

### Available Make Targets

```bash
make help          # Show all targets
make run-local     # Run simulation locally
make run-cluster   # Submit SLURM batch job
make combine       # Combine cluster array results
make figures       # Generate figures
make tables        # Generate tables
make report        # Render report
make clean         # Remove outputs
make all           # Full local pipeline
```

## Requirements

```r
install.packages(c(
  "tidyverse",
  "SuperLearner",
  "furrr",
  "progressr",
  "ranger",
  "glmnet",
  "xgboost",
  "nnet"
))
```

## References

- Zivich PN, Breskin A. Machine learning for causal inference: on the use of cross-fit estimators. *Epidemiology*. 2021;32(3):393-401. [PMID: 33591058](https://pubmed.ncbi.nlm.nih.gov/33591058/)
