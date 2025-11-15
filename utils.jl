using Printf
using MriReconstructionToolbox: pretty_bytes

const MEMORY_SAMPLING_INTERVAL = Ref{Int}(1_000)  # in microseconds

function benchmark_bart()
    run(`./benchmark_bart version`)
end

function benchmark_bart_memory()
    run(`./benchmark_bart_memory version`)
end

function benchmark_bart_memory(cmd, args::Vararg{Array{ComplexF32}}; kwargs...)
    benchmark_bart(cmd, args...; benchmark_memory=true, kwargs...)
end

function benchmark_bart(cmd, args::Vararg{Array{ComplexF32}}; benchmark_memory=false, kwargs...)
    # Check input variables
    if isdispatchtuple(args) || isempty(cmd)
        @warn "Usage: benchmark_bart(<command>, <arguments...>\n\n"
        return nothing
    end

    nargin = length(args)
    name = mktempdir()
    infiles = [name * "/in" * string(idx) for idx in 1:nargin]

    for idx in 1:nargin
        write_cfl(infiles[idx], args[idx])
    end

    ## kwargs
    args_kw = ""

    for idx in 1:length(kwargs)
        key = string(keys(kwargs)[idx])
        infiles_kw = name * "/in_" * key
        write_cfl(infiles_kw, collect(values(kwargs))[idx])

        args_kw = args_kw * "-" * key * " " * infiles_kw * " "
    end

    nargout = 1
    outfiles = [name*"/out"*string(idx) for idx in 1:nargout]

    if benchmark_memory
        shell_cmd = "./benchmark_bart_memory"
    else
        shell_cmd = "./benchmark_bart"
    end
    cmd_split = split(cmd)
    args_split = split(args_kw)

    run(`$shell_cmd $cmd_split $args_split $infiles $outfiles`)

    rm(name; recursive=true)
end

usleep(usecs) = begin
    ccall(:usleep, Cint, (Cuint,), usecs)
    yield()
end

function measure_memory(
    ready, T, should_finish::Ref{Bool}, memory_sampling_interval::Int, verbose
)
    #@printf("%.6f Starting baseline memory measurement...\n", time() - T)
    #flush(stdout)
    GC.gc()
    baseline_mem = Base.gc_live_bytes()
    verbose && @printf("Baseline memory: %s\n", pretty_bytes(baseline_mem))
    verbose && flush(stdout)
    #@printf("%.6f Starting memory monitoring...\n", time() - T)
    #flush(stdout)
    #current_mems = Int[]
    put!(ready, true)
    max_mem = 0
    counter = 0
    while !should_finish[]
        GC.gc()
        current_mem = Base.gc_live_bytes() - baseline_mem
        #push!(current_mems, current_mem)
        if current_mem > max_mem
            max_mem = current_mem
        end
        counter += 1
        usleep(memory_sampling_interval)
    end
    #for mem in current_mems
    #    @printf("Memory usage sample: %d bytes\n", mem)
    #end
    #flush(stdout)
    verbose && @printf(
        "Memory monitoring finished after %d samples, max memory: %s\n",
        counter,
        pretty_bytes(max_mem)
    )
    verbose && flush(stdout)
    return counter < 3 ? nothing : max_mem
end

function benchmark_memory(
    f::Function;
    min_samples=3,
    max_trials=20,
    memory_sampling_interval=MEMORY_SAMPLING_INTERVAL[],
    verbose=true,
)
    if Threads.nthreads() == 1
        println("Memory benchmarking is not supported with a single thread.")
        return nothing
    end
    should_finish = Ref{Bool}(false)
    try
        max_mems = Float64[]
        for i in 1:max_trials
            T = time()
            GC.gc(true)
            verbose && @printf("Starting memory benchmark run %d...\n", i)
            verbose && flush(stdout)
            ready = Channel{Bool}(1)
            should_finish[] = false
            #Threads.@spawn run_gc_while(ready, T, should_finish, gc_interval)
            #take!(ready) # Wait until the GC monitoring task is ready
            t = Threads.@spawn measure_memory(
                ready, T, should_finish, memory_sampling_interval, verbose
            )
            take!(ready) # Wait until the memory monitoring task is ready
            sleep(0.1) # Give some time to settle
            f()
            #@printf("Norm of result: %.6f\n", norm(x))
            #@printf("%.6f Finished benchmark run %d.\n", time() - T, i)
            #flush(stdout)
            should_finish[] = true
            max_mem = fetch(t)
            if isnothing(max_mem)
                verbose && @printf(
                    "Run %d: Not enough memory samples collected, ignoring this run.\n",
                    i
                )
            else
                push!(max_mems, max_mem)
                if length(max_mems) >= min_samples
                    break
                end
            end
        end
        avg_max_mem = isempty(max_mems) ? 0 : median(max_mems)
        mem_str = MriReconstructionToolbox.pretty_bytes(round(Int, avg_max_mem))
        verbose && @printf(
            "Median max Julia memory during execution over %d runs: %s\n",
            length(max_mems),
            mem_str
        )
        return avg_max_mem
    catch e
        should_finish[] = true
        rethrow(e)
    end
end

benchmark_memory(; verbose=false) do
    rand(1000, 1000)
    sleep(1)
end
