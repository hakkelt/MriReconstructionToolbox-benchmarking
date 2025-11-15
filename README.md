# MriReconstructionToolbox.jl Benchmarking

Performance benchmarks comparing MRI reconstruction frameworks for 2D and 3D compressed sensing MRI reconstruction.

## Overview

This repository contains benchmarking scripts to compare the runtime and memory performance of three MRI reconstruction frameworks:
- **MriReconstructionToolbox.jl** (Julia) - A new Julia-based reconstruction framework with enhanced modularity, flexibility, and performance
- **MRIReco.jl** (Julia) - An established Julia MRI reconstruction package
- **BART** (C/Python) - Berkeley Advanced Reconstruction Toolbox

The benchmarks evaluate various reconstruction scenarios with different regularization techniques on simulated data.

## Benchmark Scenarios

### 1. Single-Coil Single-Slice (2D_sc_ss)
- **Image size**: 256×256
- **Scripts**: `2D_shepp-logan_*.jl`
- **Phantom**: Shepp-Logan phantom
- **Acceleration**: 3x variable density undersampling along the phase-encoding direction

### 2. Multi-Coil Single-Slice (2D_mc_ss)
- **Image size**: 256×256
- **Number of coils**: 8
- **Scripts**: `multicoil_2D_shepp-logan_*.jl`
- **Includes**: Coil sensitivity maps
- **Acceleration**: 3x variable density undersampling along the phase-encoding direction

### 3. Multi-Coil Multi-Slice (2D_mc_ms)
- **Image size**: 256×256×30
- **Number of coils**: 8
- **Scripts**: `multicoil_multislice_shepp-logan_*.jl`
- **Includes**: Coil sensitivity maps
- **Acceleration**: 3x variable density undersampling along the phase-encoding direction

## Reconstruction Methods Tested

Each scenario benchmarks the following reconstruction methods:

1. **Direct Reconstruction** - Adjoint/inverse Fourier transform
2. **Tikhonov Regularization** - L2 regularization with CGNR/conjugate gradient
3. **2D Wavelet Regularization** - L1 wavelet regularization with FISTA
4. **2D Total Variation** - TV regularization with ADMM
5. **Combined Regularization** - Wavelet + TV (where applicable)

## Usage

### Setup

Install the required Julia packages:

```bash
julia --project="." -e 'using Pkg; Pkg.instantiate()'
```

Ensure BART is installed and added to PATH. Verify installation with:
```bash
bart version
```
Also, if you plan to run memory benchmarks for BART, ensure Valgrind is installed. You can verify installation with:
```bash
valgrind --version
```

### Running Benchmarks

#### Quick Demo

Run a quick demonstration of MriReconstructionToolbox.jl:

```bash
julia --project="." demo.jl
```

#### Single Benchmark Run

For a specific scenario with a given number of threads:

```bash
# Runtime benchmarks
JULIA_NUM_THREADS=8 julia --project="." 2D_shepp-logan_runtime.jl

# Memory benchmarks
JULIA_NUM_THREADS=2 julia --project="." 2D_shepp-logan_memory.jl
```

#### Full Benchmark Suite

Run all benchmarks across multiple thread counts using the provided SLURM job scripts (SLURM is optional, one can run the scripts directly):

```bash
sbatch benchmark_job_2D_sc_ss.sh
sbatch benchmark_job_2D_mc_ss.sh
sbatch benchmark_job_2D_mc_ms.sh
```

These scripts test with 1, 2, 4, 8, and 16 threads, plus a memory benchmark run with 2 threads.

### Analyzing Results

Generate CSV pivot tables from the raw benchmark output:

```bash
julia --project="." generate_pivot_tables.jl
```

This creates CSV files in the `results/` directory:
- `single-coil_single-slice_runtime.csv`
- `single-coil_single-slice_memory.csv`
- `multi-coil_single-slice_runtime.csv`
- `multi-coil_single-slice_memory.csv`
- `multi-coil_multi-slice_runtime.csv`
- `multi-coil_multi-slice_memory.csv`

Visualize results using the Jupyter notebooks:
- `2D_shepp-logan.ipynb`
- `multicoil_2D_shepp-logan.ipynb`
- `generate_figure.ipynb`

## Benchmark Methodology

### Runtime Benchmarks

Runtime benchmarks for Julia code use [BenchmarkTools.jl](https://github.com/JuliaCI/BenchmarkTools.jl). For BART, a custom wrapper measures wall-clock time.

### Memory Benchmarks

Memory benchmarks measure peak heap memory usage:
- Runs on a separate thread to monitor memory while reconstruction executes
- Samples memory every 1ms (configurable)
- Reports median maximum memory across multiple runs
- Requires `JULIA_NUM_THREADS >= 2`
For BART, Valgrind's Massif tool is used to measure memory usage.
