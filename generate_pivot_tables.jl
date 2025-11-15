# Generate pivot tables for benchmark results
# Creates 3 tables (one per dataset) with methods as rows and frameworks×threads as columns
using Printf

RESULTS_DIR = joinpath(@__DIR__, "results")
OUT_DIR = joinpath(@__DIR__, "results")

dataset_label(scms::Tuple{SubString{String},SubString{String}}) = begin
    (a,b) = scms
    if a == "sc" && b == "ss"
        "single-coil single-slice"
    elseif a == "mc" && b == "ss"
        "multi-coil single-slice"
    elseif a == "mc" && b == "ms"
        "multi-coil multi-slice"
    else
        "unknown"
    end
end

function to_seconds(val::AbstractString, unit::AbstractString)
    x = parse(Float64, replace(val, "," => ""))
    u = lowercase(unit)
    if u == "ns"
        return x * 1e-9
    elseif u == "μs" || u == "us"
        return x * 1e-6
    elseif u == "ms"
        return x * 1e-3
    elseif u == "s"
        return x
    else
        return NaN
    end
end

function to_bytes(val::AbstractString, unit::AbstractString)
    x = parse(Float64, replace(val, "," => ""))
    u = uppercase(unit)
    if u == "B"
        return round(Int, x)
    elseif u == "KIB"
        return round(Int, x * 1024)
    elseif u == "MIB"
        return round(Int, x * 1024^2)
    elseif u == "GIB"
        return round(Int, x * 1024^3)
    elseif u == "KB"
        return round(Int, x * 1000)
    elseif u == "MB"
        return round(Int, x * 1000^2)
    elseif u == "GB"
        return round(Int, x * 1000^3)
    else
        return 0
    end
end

const RE_FILE_RUNTIME = r"^2D_(sc|mc)_(ss|ms)_t(\d+)\.txt$"
const RE_FILE_MEMORY  = r"^2D_(sc|mc)_(ss|ms)_t(\d+)_mem\.txt$"
const RE_BENCH_MEDIAN = r"Time\s*\(median\)\s*:\s*([\d\.,]+)\s*(ns|μs|us|ms|s)"i
const RE_BART_MEDIAN  = r"Median\s+runtime\s*:\s*([\d\.,]+)\s*(ns|μs|us|ms|s)"i
const RE_MEM_JULIA_MEDIAN = r"Median\s+max\s+Julia\s+memory.*?:\s*([\d\.,]+)\s*(B|KiB|MiB|GiB|KB|MB|GB)"i
const RE_MEM_BART_PEAK    = r"Peak\s+memory\s+usage\s*:\s*([\d\.,]+)\s*(B|KiB|MiB|GiB|KB|MB|GB)"i

# BART baseline memory (assumed constant since not measured separately)
const BART_BASELINE_MEMORY_BYTES = Int(round(3.44 * 1024^2))  # 3.44 MB in bytes

detect_framework(line::String) =
    occursin("MriReconstructionToolbox Reconstructions", line) || occursin("MriReconstructionToolbox Memory", line) ? "MriReconstructionToolbox" :
    occursin("BART Reconstructions", line) || occursin("BART Memory", line) ? "BART" :
    occursin("MRIReco Reconstructions", line) || occursin("MRIReco Memory", line) ? "MRIReco" : nothing

function detect_method(line::String)
    s = strip(line)
    if isempty(s)
        return nothing
    end
    if startswith(s, "BART ") || startswith(s, "MRIReco ") || startswith(s, "MRT ")
        parts = split(s, ' '; limit=2)
        return length(parts) == 2 ? parts[2] : s
    else
        return nothing
    end
end

function is_baseline_measurement(line::String)
    s = strip(line)
    # Only match BART baseline section headers, not internal baseline lines
    return occursin(r"^BART\s+(baseline|startup)"i, s)
end

function parse_file(path::String)
    fname = splitpath(path)[end]
    m_runtime = match(RE_FILE_RUNTIME, fname)
    m_memory = match(RE_FILE_MEMORY, fname)
    
    if m_runtime === nothing && m_memory === nothing
        return NamedTuple[]
    end
    
    m = m_runtime !== nothing ? m_runtime : m_memory
    is_memory_file = m_memory !== nothing
    
    ds = dataset_label((m.captures[1], m.captures[2]))
    threads = parse(Int, m.captures[3])

    rows = NamedTuple[]
    framework::Union{Nothing,String} = nothing
    method::Union{Nothing,String} = nothing
    pend_time::Union{Nothing,Float64} = nothing
    pend_mem::Union{Nothing,Int} = nothing
    bart_baseline_time::Union{Nothing,Float64} = nothing
    bart_baseline_mem::Union{Nothing,Int} = nothing

    flush! = function()
        if framework !== nothing && method !== nothing
            if (!is_memory_file && pend_time !== nothing) ||
               (is_memory_file && pend_mem !== nothing)
                # Subtract BART baselines
                final_time = pend_time
                final_mem = pend_mem
                if framework == "BART"
                    if pend_time !== nothing && bart_baseline_time !== nothing
                        final_time = max(0.0, pend_time - bart_baseline_time)
                    end
                    if pend_mem !== nothing
                        # Use measured baseline if available, otherwise use constant
                        baseline = bart_baseline_mem !== nothing ? bart_baseline_mem : BART_BASELINE_MEMORY_BYTES
                        final_mem = max(0, pend_mem - baseline)
                    end
                end
                
                push!(rows, (
                    dataset = ds,
                    threads = threads,
                    framework = framework,
                    method = method,
                    median_time_s = final_time,
                    peak_mem_bytes = final_mem,
                ))
            end
        end
        method = nothing
        pend_time = nothing
        pend_mem = nothing
        return nothing
    end

    for line in eachline(path)
        if (fw = detect_framework(line)) !== nothing
            flush!()
            framework = fw
            # Reset BART baseline for this section
            if framework == "BART"
                bart_baseline_time = nothing
                bart_baseline_mem = nothing
            end
            continue
        end

        # Check if this is a baseline measurement line
        if is_baseline_measurement(line)
            flush!()
            method = nothing  # Don't set method for baseline
            continue
        end

        if (meth = detect_method(line)) !== nothing
            flush!()
            method = meth
            continue
        end

        if (m1 = match(RE_BENCH_MEDIAN, line)) !== nothing
            pend_time = to_seconds(m1.captures[1], m1.captures[2])
            continue
        elseif (m1 = match(RE_BART_MEDIAN, line)) !== nothing
            t = to_seconds(m1.captures[1], m1.captures[2])
            # If we have no method set, this is a baseline measurement
            if framework == "BART" && method === nothing
                bart_baseline_time = t
            else
                pend_time = t
            end
            continue
        end

        if (mm = match(RE_MEM_JULIA_MEDIAN, line)) !== nothing
            pend_mem = to_bytes(mm.captures[1], mm.captures[2])
            continue
        elseif (mm = match(RE_MEM_BART_PEAK, line)) !== nothing
            m = to_bytes(mm.captures[1], mm.captures[2])
            # If we have no method set, this is a baseline measurement
            if framework == "BART" && method === nothing
                bart_baseline_mem = m
            else
                pend_mem = m
            end
            continue
        end
    end

    flush!()
    return rows
end

function normalize_method_name(method::String)
    # Remove framework prefixes to get the base method name
    m = replace(method, r"^MRT\s+" => "")
    m = replace(m, r"^BART\s+" => "")
    m = replace(m, r"^MRIReco\s+" => "")
    
    # Remove algorithm suffix (e.g., " with FISTA", " with CGNR", " with ADMM")
    # to group methods that use different algorithms for the same regularization
    m = replace(m, r"\s+with\s+\w+$" => "")
    
    return m
end

function main()
    isdir(RESULTS_DIR) || error("Results directory not found: $RESULTS_DIR")
    files = sort(filter(f -> endswith(f, ".txt"), readdir(RESULTS_DIR; join=true)))
    isempty(files) && error("No .txt result files found in $RESULTS_DIR")

    # Parse all files
    all_rows = NamedTuple[]
    for f in files
        append!(all_rows, parse_file(f))
    end

    # Group by dataset
    datasets = unique([r.dataset for r in all_rows])
    
    for dataset in datasets
        dataset_rows = filter(r -> r.dataset == dataset, all_rows)
        
        # Separate runtime and memory
        runtime_rows = filter(r -> r.median_time_s !== nothing, dataset_rows)
        memory_rows = filter(r -> r.peak_mem_bytes !== nothing, dataset_rows)
        
        # Get unique methods and threads
        all_methods = unique([normalize_method_name(r.method) for r in dataset_rows])
        threads_list = sort(unique([r.threads for r in dataset_rows]))
        frameworks = ["MriReconstructionToolbox", "BART", "MRIReco"]
        
        # Generate runtime table
        runtime_file = joinpath(OUT_DIR, replace(dataset, " " => "_") * "_runtime.csv")
        open(runtime_file, "w") do io
            # Header
            print(io, "Method")
            for fw in frameworks
                fw_short = fw == "MriReconstructionToolbox" ? "MRT" : fw
                for t in threads_list
                    print(io, ",", fw_short, " t=", t)
                end
            end
            println(io)
            
            # Data rows
            for method in all_methods
                print(io, "\"", method, "\"")
                for fw in frameworks
                    for t in threads_list
                        matching = filter(r -> r.threads == t && 
                                             r.framework == fw && 
                                             normalize_method_name(r.method) == method &&
                                             r.median_time_s !== nothing, 
                                        runtime_rows)
                        if !isempty(matching)
                            @printf(io, ",%.6f", matching[1].median_time_s)
                        else
                            print(io, ",")
                        end
                    end
                end
                println(io)
            end
        end
        println("Generated: ", runtime_file)
        
        # Generate memory table
        memory_file = joinpath(OUT_DIR, replace(dataset, " " => "_") * "_memory.csv")
        open(memory_file, "w") do io
            # Header
            print(io, "Method")
            for fw in frameworks
                fw_short = fw == "MriReconstructionToolbox" ? "MRT" : fw
                print(io, ",", fw_short, " memory")
            end
            println(io)
            
            # Data rows
            for method in all_methods
                print(io, "\"", method, "\"")
                for fw in frameworks
                    matching = filter(r -> r.framework == fw && 
                                         normalize_method_name(r.method) == method &&
                                         r.peak_mem_bytes !== nothing, 
                                    memory_rows)
                    if !isempty(matching)
                        # Use the first available memory measurement (typically from t=2)
                        mem_mb = matching[1].peak_mem_bytes / (1024^2)
                        @printf(io, ",%.2f", mem_mb)
                    else
                        print(io, ",")
                    end
                end
                println(io)
            end
        end
        println("Generated: ", memory_file)
    end
end

main()
