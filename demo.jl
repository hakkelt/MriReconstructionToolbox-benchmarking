using MriReconstructionToolbox
using ProximalAlgorithms: VuCondat

# Simulation using MriReconstructionToolbox's functions
nx, ny, nz, nc, acceleration = 128, 128, 30, 8, 3
pdf = VariableDensitySampling(PolynomialDistribution(), acceleration)
pattern = create_sampling_pattern(pdf, (nx, ny))
xᵍᵗ = shepp_logan(nx, ny, nz)
x = xᵍᵗ + 0.03f0 * randn(ComplexF32, nx, ny, nz)
smaps = repeat(coil_sensitivities(nx, ny, nc), outer=(1, 1, 1, nz))
acq_info = AcquisitionInfo(image_size=(nx, ny), subsampling=pattern, sensitivity_maps=smaps)
data = simulate_acquisition(x, acq_info)

# High-level interface: Reconstruction with different regularizations
x̂₁ = reconstruct(data) # direct reconstruction
x̂₂ = reconstruct(data, L1Wavelet2D(0.05); maxit=50) # 2D wavelet regularization
x̂₃ = reconstruct(data, TotalVariation3D(0.01), VuCondat(beta_f=1.0)) # 3D TV reg. + custom alg.
x̂₄ = reconstruct(data, (L1Wavelet2D(0.05), TotalVariation3D(0.01))) # composite regularization

# Low-level interface: Custom reconstruction workflow
ℳ = get_subsampling_operator(data)
ℱ = get_fourier_operator(data)
𝒮 = get_sensitivity_map_operator(data)
𝒜 = ℳ * ℱ * 𝒮
b = data.kspace_data
x̂₅ = 𝒜' * b # direct reconstruction as adjoint operation
v = Variable(x̂₅) # use direct reconstruction as initial guess
𝒲 = BatchOp(WaveletOp(ComplexF32, wavelet(WT.db4), (nx, ny)), nz) # 2D WT repeated over 3D
x̂₆, it = @minimize ls(𝒜 * v - b) + 0.05 * norm(𝒲 * v, 1) with ADMM(maxit=10)
println("Reconstruction completed in $it iterations.")

