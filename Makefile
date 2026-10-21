# Makefile for Out-of-Sample Validation Simulation Study
# Usage:
#   make run-local    # Run simulation locally
#   make run-cluster  # Submit batch job to cluster
#   make combine      # Combine cluster results
#   make report       # Render report
#   make all          # Full pipeline (local)
#   make clean        # Remove outputs

# Configuration
N_SIM       ?= 100
N_OBS       ?= 900
N_CORES     ?= 4
SEED        ?= 123

# Directories
CODE_DIR    := code
OUTPUT_DIR  := output
FIG_DIR     := figures
REPORT_DIR  := report

# Files
SIM_RESULTS := $(OUTPUT_DIR)/sim_results.rds
SIM_SUMMARY := $(OUTPUT_DIR)/sim_summary.csv
COMBINED    := $(OUTPUT_DIR)/sim_results_combined.rds

# Source files (for dependencies)
R_SOURCES   := $(CODE_DIR)/config.R \
               $(CODE_DIR)/data_gen.R \
               $(CODE_DIR)/nuisance.R \
               $(CODE_DIR)/sample_split.R \
               $(CODE_DIR)/cross_fit.R \
               $(CODE_DIR)/dbl_cross_fit.R \
               $(CODE_DIR)/est_fun.R \
               $(CODE_DIR)/sim_fun.R

# ============================================================
# Main targets
# ============================================================

.PHONY: all clean run-local run-cluster combine figures tables manuscript report help

all: $(SIM_RESULTS) figures tables report

help:
	@echo "Available targets:"
	@echo "  run-local    - Run simulation locally (N_SIM=$(N_SIM), N_CORES=$(N_CORES))"
	@echo "  run-cluster  - Submit SLURM batch job"
	@echo "  combine      - Combine cluster array job results"
	@echo "  figures      - Generate figures"
	@echo "  tables       - Generate manuscript results table and in-text numbers"
	@echo "  manuscript   - Build the LaTeX manuscript (runs tables first)"
	@echo "  report       - Render report"
	@echo "  clean        - Remove output files"
	@echo ""
	@echo "Override defaults: make run-local N_SIM=500 N_CORES=8"

# ============================================================
# Simulation
# ============================================================

# Local run
run-local: $(SIM_RESULTS)

$(SIM_RESULTS): $(R_SOURCES) $(CODE_DIR)/run_sim_local.R
	Rscript $(CODE_DIR)/run_sim_local.R $(N_SIM) $(N_OBS) $(N_CORES) $(SEED)

# Cluster run (submits job, doesn't wait)
# Pass parameters via environment variables
run-cluster:
	N_SIM_PER_TASK=$(N_SIM) N_OBS=$(N_OBS) SEED=$(SEED) sbatch $(CODE_DIR)/batch_subm.sh
	@echo "Submitted batch job. Run 'make combine' after jobs complete."

# Combine cluster results
combine: $(COMBINED)

$(COMBINED): $(wildcard $(OUTPUT_DIR)/sim_results_*.rds)
	Rscript $(CODE_DIR)/combine_results.R

# ============================================================
# Figures and Tables
# ============================================================

figures: $(SIM_RESULTS)
	Rscript $(CODE_DIR)/fig_gen.R

tables:
	Rscript $(CODE_DIR)/tab_gen.R

# ============================================================
# Manuscript (LaTeX)
# ============================================================

MANUSCRIPT  := 2026_10_21-causal-oos-validation

manuscript: tables
	cd manuscript && latexmk -pdf -interaction=nonstopmode $(MANUSCRIPT).tex

# ============================================================
# Report
# ============================================================

report: $(REPORT_DIR)/report.html

$(REPORT_DIR)/report.html: $(REPORT_DIR)/report.qmd $(SIM_RESULTS)
	quarto render $(REPORT_DIR)/report.qmd

# ============================================================
# Clean
# ============================================================

clean:
	rm -f $(OUTPUT_DIR)/*.rds
	rm -f $(OUTPUT_DIR)/*.csv
	rm -f $(OUTPUT_DIR)/*.Rout
	rm -f $(FIG_DIR)/*.png $(FIG_DIR)/*.pdf
	rm -rf $(REPORT_DIR)/*_files
	rm -f $(REPORT_DIR)/*.html $(REPORT_DIR)/*.pdf
