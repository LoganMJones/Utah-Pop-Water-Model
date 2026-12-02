# One-at-a-time ±% sensitivity for the population model
# Change one input, rerun, compare totals at selected years.

function sensitivity(u0, β, μ, share, M, t0, t1;
                     check_years = (t0 + 5, t0 + 15, t1),  # e.g. 2030, 2040, 2050 when t0=2025
                     outfile = "Data/Clean/model/pop/population_sensitivity_$(t0)_$(t1).csv")

    scenarios = [
        ("baseline",        β,      μ,      M),
        ("births −10%",     0.90β,  μ,      M),
        ("births +10%",     1.10β,  μ,      M),
        ("births −20%",     0.80β,  μ,      M),  # continued decline like 2016→2024
        ("deaths −10%",     β,      0.90μ,  M),
        ("deaths +10%",     β,      1.10μ,  M),
        ("migration −10%",  β,      μ,      0.90M),
        ("migration +10%",  β,      μ,      1.10M),
        ("migration −25%",  β,      μ,      0.75M),
        ("migration +25%",  β,      μ,      1.25M),
    ]

    labels = String[]
    sols = Any[]
    base_pop = Dict{Int, Float64}()

    col_pop = Dict(y => Int[] for y in check_years)
    col_pct = Dict(y => Float64[] for y in check_years)

    for (name, b, d, mig) in scenarios
        sol = run_model(u0, b, d, share, mig, t0, t1)
        push!(labels, name)
        push!(sols, sol)

        for y in check_years
            p = sum(sol(Float64(y)))
            if name == "baseline"
                base_pop[y] = p
            end
            push!(col_pop[y], round(Int, p))
            push!(col_pct[y], round(100 * (p - base_pop[y]) / base_pop[y], digits = 2))
        end
    end

    table = DataFrame(scenario = labels)
    for y in check_years
        table[!, Symbol("pop_$y")] = col_pop[y]
        table[!, Symbol("pct_$y")] = col_pct[y]
    end

    mkpath(dirname(outfile))
    CSV.write(outfile, table)
    println(table)
    return (sols = sols, labels = labels, table = table)
end
