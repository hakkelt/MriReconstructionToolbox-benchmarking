#!/bin/bash
#SBATCH --partition=cpu
#SBATCH --job-name=2D_mc_ss
#SBATCH --time=02:00:00
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem-per-cpu=4000M
#SBATCH --array=0-5

THREADS=(1 2 4 8 16 2)
export JULIA_NUM_THREADS=${THREADS[$SLURM_ARRAY_TASK_ID]}

BASE_NAME=2D_mc_ss_t${JULIA_NUM_THREADS}
if [ "${SLURM_ARRAY_TASK_ID}" -eq 5 ]; then
    SCRIPT=multicoil_2D_shepp-logan_memory.jl
    julia --project="." "./$SCRIPT" > "./results/${BASE_NAME}_mem.txt"
else
    SCRIPT=multicoil_2D_shepp-logan_runtime.jl
    julia --project="." "./$SCRIPT" > "./results/${BASE_NAME}.txt"
fi
