using MriReconstructionToolbox
using BenchmarkTools
using BartIO
using MRIReco
using ThreadPinning

include("utils.jl")

pinthreads(:affinitymask)

# Bench config for multicoil multislice demo
BenchmarkTools.DEFAULT_PARAMETERS.samples = 10
BenchmarkTools.DEFAULT_PARAMETERS.seconds = 120
MEMORY_SAMPLING_INTERVAL[] = 1_000  # in microseconds

println("Multi-coil multi-slice Shepp-Logan Phantom Reconstruction Demo")
nx, ny, nz, nc = 256, 256, 30, 8
println("Data size: $(nx)x$(ny)x$(nz), coils: $(nc)")
if !isdefined(Main, :versioninfo)
    using InteractiveUtils
end
versioninfo()
println()

# Sampling and data simulation (2D subsampling per slice)
pdf = VariableDensitySampling(PolynomialDistribution(3), 3.0, 0.1)
W = MriReconstructionToolbox.construct_weights(pdf, (nx,))
pattern = create_sampling_pattern(pdf, (nx, ny))
xᵍᵗ = shepp_logan(nx, ny, nz)
noise_level = 0.03f0
x = xᵍᵗ + noise_level * randn(ComplexF32, nx, ny, nz)
# coil sensitivities per slice: repeat 2D smaps across z
tmp_smaps = coil_sensitivities(nx, ny, nc)                  # (nx, ny, nc)
smaps = repeat(tmp_smaps, outer=(1, 1, 1, nz))              # (nx, ny, nc, nz)
acq_info = AcquisitionInfo(is3D=false, image_size=(nx, ny), subsampling=pattern, sensitivity_maps=smaps)
data = simulate_acquisition(x, acq_info)

# BART inputs
ENV["OMP_NUM_THREADS"] = Threads.nthreads()
bart_ksp = reshape(MriReconstructionToolbox.get_full_kspace(data), nx, ny, 1, nc, 1, 1, 1, 1, 1, 1, nz)
bart_smaps = reshape(smaps, nx, ny, 1, nc, 1, 1, 1, 1, 1, 1, nz)
MriReconstructionToolbox.alternate_sign!(bart_ksp, 1, 2);

# MRIReco inputs (stacked per-slice acquisitions)
traj = MRIReco.CartesianTrajectory(Float32, ny, nx)
subsampleIndices = LinearIndices((nx, ny))[MriReconstructionToolbox.to_displayable_mask(pattern, (nx, ny))]
mrireco_ksp = reshape(bart_ksp, :, nc, nz)[subsampleIndices, :, :]
mrireco_ksp = reshape([mrireco_ksp[:, :, s] for s in 1:nz], 1, nz, 1)
acq = MRIReco.AcquisitionData(
    traj,
    mrireco_ksp;
    encodingSize=(nx, ny),
    idx=[subsampleIndices],
)

nothing
