include("./multicoil_2D_shepp-logan_setup.jl")

println()
println(" =========================== MRIReco Reconstructions ========================= ")
flush(stdout)

println()
println("MRIReco Direct reconstruction")
flush(stdout)
params = Dict{Symbol,Any}()
params[:reco] = "direct"
params[:reconSize] = (nx, ny)
params[:senseMaps] = reshape(smaps, nx, ny, 1, nc)
reconstruction(acq, params) # warm-up
benchmark_memory(() -> reconstruction(acq, params))
flush(stdout)

println()
println("MRIReco Tikhonov regularization with CGNR")
flush(stdout)
params = Dict{Symbol,Any}()
params[:reco] = "multiCoil"
params[:reg] = MRIReco.L2Regularization(0.5)
params[:senseMaps] = reshape(smaps, nx, ny, 1, nc)
params[:reconSize] = (nx, ny)
params[:iterations] = 20
params[:relTol] = 0
params[:solver] = MRIReco.CGNR
params[:normalizeReg] = MRIReco.MeasurementBasedNormalization()
reconstruction(acq, params) # warm-up
benchmark_memory(() -> reconstruction(acq, params))
flush(stdout)

println()
println("MRIReco 2D Wavelet regularization with FISTA")
flush(stdout)
params = Dict{Symbol,Any}()
params[:reco] = "multiCoil"
params[:reg] = MRIReco.L1Regularization(0.1)
params[:sparseTrafo] = "Wavelet"
params[:senseMaps] = reshape(smaps, nx, ny, 1, nc)
params[:reconSize] = (nx, ny)
params[:iterations] = 50
params[:relTol] = 0
params[:solver] = MRIReco.FISTA
params[:normalizeReg] = MRIReco.MeasurementBasedNormalization()
reconstruction(acq, params) # warm-up
benchmark_memory(() -> reconstruction(acq, params))
flush(stdout)

println()
println("MRIReco 2D Total Variation regularization with ADMM")
flush(stdout)
params = Dict{Symbol,Any}()
params[:reco] = "multiCoil"
params[:reg] = MRIReco.TVRegularization(0.1, shape = (nx, ny))
params[:senseMaps] = reshape(smaps, nx, ny, 1, nc)
params[:reconSize] = (nx, ny)
params[:iterations] = 20
params[:iterationsCG] = 10
params[:absTol] = 0
params[:relTol] = 0
params[:tolInner] = 0.0
params[:solver] = MRIReco.ADMM
params[:normalizeReg] = MRIReco.MeasurementBasedNormalization()
reconstruction(acq, params) # warm-up
benchmark_memory(() -> reconstruction(acq, params))
flush(stdout)

println()
println(" =========================== MriReconstructionToolbox Reconstructions ========================= ")
flush(stdout)

println()
println("MRT Direct reconstruction")
flush(stdout)
reconstruct(data; verbose=false, threaded=false) # warm-up
benchmark_memory(() -> reconstruct(data; verbose=false, threaded=false))
flush(stdout)

println()
println("MRT Tikhonov regularization with CGNR")
flush(stdout)
reconstruct(data, Tikhonov(0.5); maxit=2, tol=0.0, verbose=false, threaded=false) # warm-up
benchmark_memory(() -> reconstruct(data, Tikhonov(0.5); maxit=5, tol=0.0, verbose=false, threaded=false))
flush(stdout)

println()
println("MRT 2D Wavelet regularization with FISTA")
flush(stdout)
reconstruct(data, L1Wavelet2D(0.005); maxit=10, verbose=false, threaded=false) # warm-up
benchmark_memory(() -> reconstruct(data, L1Wavelet2D(0.005); maxit=50, verbose=false, threaded=false))
flush(stdout)

println()
println("MRT 2D Total Variation regularization with ADMM")
flush(stdout)
reconstruct(data, TotalVariation2D(0.003); maxit=10, verbose=false, threaded=false) # warm-up
benchmark_memory(() -> reconstruct(data, TotalVariation2D(0.003); maxit=20, verbose=false, threaded=false))
flush(stdout)

println()
println("MRT 2D Wavelet + 2D Total Variation regularization with ADMM")
flush(stdout)
reconstruct(data, (L1Wavelet2D(0.005), TotalVariation2D(0.005)); maxit=10, verbose=false, threaded=false) # warm-up
benchmark_memory(() -> reconstruct(data, (L1Wavelet2D(0.005), TotalVariation2D(0.005)); maxit=20, verbose=false, threaded=false))
flush(stdout)

println()
println(" =========================== BART Reconstructions ========================= ")
println("BART Baseline memory")
flush(stdout)
ENV["OMP_NUM_THREADS"] = Threads.nthreads()
benchmark_bart_memory()

println()
println("BART Direct reconstruction")
flush(stdout)
benchmark_bart_memory("pics -d0 -i1", bart_ksp, bart_smaps)
flush(stdout)

println()
println("BART Tikhonov regularization with CGNR")
flush(stdout)
benchmark_bart_memory("pics -d0 -i20 -l2 -r 0.5", bart_ksp, bart_smaps)
flush(stdout)

println()
println("BART Wavelet normalization with FISTA")
flush(stdout)
benchmark_bart_memory("pics -d0 -i50 -RW:3:0:0.05", bart_ksp, bart_smaps)
flush(stdout)

println()
println("BART Total Variation normalization with ADMM")
flush(stdout)
benchmark_bart_memory("pics -d0 -i200 -RT:3:0:3.0", bart_ksp, bart_smaps)
flush(stdout)

println()
println("BART Wavelet + Total Variation normalization with ADMM")
flush(stdout)
benchmark_bart_memory("pics -d0 -i200 -RW:3:0:0.5 -RT:3:0:0.5", bart_ksp, bart_smaps)
flush(stdout)
