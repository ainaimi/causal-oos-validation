#!/usr/bin/env bash
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=20
#SBATCH --time=30-00:00:00
#SBATCH --job-name=out_of_sample
#SBATCH --mem=0
#SBATCH --array=1-6
#SBATCH --partition=naimi
#SBATCH --mail-type=ALL
#SBATCH --mail-user=anaimi@emory.edu

module purge
module load R/4.4.0

# Out-of-Sample Validation Simulation
# Array 1-6: each runs 100 iterations = 600 total

cd /home/anaimi/Out_of_Sample

Rscript --no-save --no-restore --verbose code/run_sim_cluster.R ${SLURM_ARRAY_TASK_ID} > output/sim_run_${SLURM_ARRAY_TASK_ID}.Rout 2>&1
