using MriReconstructionToolbox
using BenchmarkTools
using BartIO
using MRIReco
using ThreadPinning

include("utils.jl")

pinthreads(:affinitymask)

# Bench config for multicoil demo
BenchmarkTools.DEFAULT_PARAMETERS.samples = 10
BenchmarkTools.DEFAULT_PARAMETERS.seconds = 20
MEMORY_SAMPLING_INTERVAL[] = 1_000  # in microseconds

println("Multi-coil 2D Shepp-Logan Phantom Reconstruction Demo")
nx, ny, nc = 256, 256, 8
println("Data size: $(nx)x$(ny), coils: $(nc)")
if !isdefined(Main, :versioninfo)
    using InteractiveUtils
end
versioninfo()
println()

# Sampling and data simulation
pdf = VariableDensitySampling(PolynomialDistribution(3), 3.0, 0.1)
W = MriReconstructionToolbox.construct_weights(pdf, (nx,))
pattern = create_sampling_pattern(pdf, (nx, ny))
xᵍᵗ = shepp_logan(nx, ny)
noise_level = 0.03f0
x = xᵍᵗ + noise_level * randn(ComplexF32, nx, ny)
smaps = coil_sensitivities(nx, ny, nc)
acq_info = AcquisitionInfo(is3D=false, image_size=(nx, ny), subsampling=pattern, sensitivity_maps=smaps)
data = simulate_acquisition(x, acq_info)

# BART inputs
ENV["OMP_NUM_THREADS"] = Threads.nthreads()
bart_ksp = reshape(MriReconstructionToolbox.get_full_kspace(data), nx, ny, 1, nc)
bart_smaps = reshape(smaps, nx, ny, 1, nc)
MriReconstructionToolbox.alternate_sign!(bart_ksp, 1, 2);

# MRIReco inputs
traj = MRIReco.CartesianTrajectory(Float32, ny, nx)
subsampleIndices = LinearIndices((nx, ny))[MriReconstructionToolbox.to_displayable_mask(pattern, (nx, ny))]
mrireco_ksp = reshape(bart_ksp, :, nc)[subsampleIndices, :]
acq = MRIReco.AcquisitionData(
    traj,
    reshape([mrireco_ksp], 1, 1, 1);
    encodingSize=(nx, ny),
    idx=[subsampleIndices],
)

nothing
