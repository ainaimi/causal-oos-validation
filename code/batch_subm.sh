#!/usr/bin/env bash
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=20
#SBATCH --time=30-00:00:00
#SBATCH --job-name=causal_oos_val
#SBATCH --mem=0
#SBATCH --array=1-6
#SBATCH --partition=naimi
#SBATCH --mail-type=ALL
#SBATCH --mail-user=anaimi@emory.edu

module purge
module load R/4.4.0

# Out-of-Sample Validation Simulation
# Parameters (set via environment or use defaults)
N_SIM_PER_TASK=${N_SIM_PER_TASK:-100}
N_OBS=${N_OBS:-900}
SEED=${SEED:-12345}

cd /home/anaimi/causal-oos-validation

echo "Task ${SLURM_ARRAY_TASK_ID}: n_sim=${N_SIM_PER_TASK}, n=${N_OBS}, seed=${SEED}"

Rscript --no-save --no-restore --verbose code/run_sim_cluster.R ${SLURM_ARRAY_TASK_ID} ${N_SIM_PER_TASK} ${N_OBS} ${SEED} > output/sim_run_${SLURM_ARRAY_TASK_ID}.Rout 2>&1
