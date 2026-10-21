#!/usr/bin/env bash
# Install R packages on cluster
# Usage: bash code/install_packages.sh

module purge
module load R/4.4.0

cd /home/anaimi/causal-oos-validation

Rscript code/install_packages.R
