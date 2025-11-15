using MriReconstructionToolbox
using BenchmarkTools
using BartIO
using MRIReco
using ThreadPinning

include("utils.jl")

pinthreads(:affinitymask)

BenchmarkTools.DEFAULT_PARAMETERS.samples = 10
BenchmarkTools.DEFAULT_PARAMETERS.seconds = 10
MEMORY_SAMPLING_INTERVAL[] = 1_000  # in microseconds

println("2D Shepp-Logan Phantom Reconstruction Demo")
nx, ny = 256, 256
println("Data size: $(nx)x$(ny)")
if !isdefined(Main, :versioninfo)
    using InteractiveUtils
end
versioninfo()

pdf = VariableDensitySampling(PolynomialDistribution(3), 3.0, 0.1)
W = MriReconstructionToolbox.construct_weights(pdf, (nx,))
pattern = create_sampling_pattern(pdf, (nx, ny))
xᵍᵗ = shepp_logan(nx, ny)
noise_level = 0.03f0
x = xᵍᵗ + noise_level * randn(ComplexF32, nx, ny)
acq_info = AcquisitionInfo(is3D=false, image_size=(nx, ny), subsampling=pattern)
data = simulate_acquisition(x, acq_info)

ENV["OMP_NUM_THREADS"] = Threads.nthreads()
ksp = MriReconstructionToolbox.get_full_kspace(data)
MriReconstructionToolbox.alternate_sign!(ksp, 1, 2);

traj = MRIReco.CartesianTrajectory(Float32, ny, nx)
subsampleIndices = vec(LinearIndices((nx,ny))[pattern[1], pattern[2]]);
acq = MRIReco.AcquisitionData(traj, reshape([reshape(ksp[pattern[1], pattern[2]], :, 1)], 1, 1, 1); encodingSize=(nx, ny), idx=[subsampleIndices]);
nothing
