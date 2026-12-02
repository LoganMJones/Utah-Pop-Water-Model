# Population ODE → residential water. Report figures: julia scripts/make_report_figs.jl

using CSV, DataFrames, DifferentialEquations

include("src/config.jl")
include("src/helpers.jl")
include("src/ODEs.jl")
include("src/water.jl")

seed_year = SEED_YEAR
end_year = END_YEAR

u0 = get_seed_population(seed_year)
β = get_β()
μ = get_μ()
share = get_migration_share()
migration = CSV.read("Data/Clean/migration.csv", DataFrame)
total = get_avg_migration(MIG_START_YEAR, MIG_END_YEAR)

pop_totals = save_totals(u0, β, μ, share, migration;
                         start_year = seed_year, end_year = end_year)

sol = run_model(u0, β, μ, share, total, seed_year, end_year)
println("Population $(seed_year): ", round(Int, sum(sol(seed_year))),
        "  →  $(end_year): ", round(Int, sum(sol(end_year))))

water = project_residential_water(pop_totals; seed_year = seed_year, end_year = end_year)
println("Residential water mid $(end_year): ",
        round(Int, water.total_af_mid[end]), " AFY")

println("Done. For report figures: julia scripts/make_report_figs.jl")
