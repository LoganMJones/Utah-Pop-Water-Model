# Rebuild every PNG under Results/report/ from clean inputs + model outputs.
# Run after `include("main.jl")` (needs population / total-M&I projection CSVs).

using CSV, DataFrames, DifferentialEquations, Statistics, CairoMakie

const ROOT = dirname(@__DIR__)
cd(ROOT)

include(joinpath(ROOT, "src/config.jl"))
include(joinpath(ROOT, "src/helpers.jl"))
include(joinpath(ROOT, "src/ODEs.jl"))
include(joinpath(ROOT, "src/plot.jl"))
include(joinpath(ROOT, "src/water.jl"))
include(joinpath(ROOT, "src/sensitivity.jl"))

mkpath(RESULTS_REPORT)
mkpath("Data/Clean/model/pop")
mkpath("Data/Clean/model/water")

seed_year, end_year = SEED_YEAR, END_YEAR
u0 = get_seed_population(seed_year)
β, μ, share = get_β(), get_μ(), get_migration_share()
migration = CSV.read("Data/Clean/migration.csv", DataFrame)
total = get_avg_migration(MIG_START_YEAR, MIG_END_YEAR)

pop_path = "Data/Clean/model/pop/population_totals_$(seed_year)_$(end_year).csv"
pop = if isfile(pop_path)
    CSV.read(pop_path, DataFrame)
else
    save_totals(u0, β, μ, share, migration;
                start_year = seed_year, end_year = end_year, file = pop_path)
end

# ---- Population figs -----------------------------------------------------------
fig_pop = plot_totals(u0, β, μ, share, migration;
    start_year = seed_year, end_year = end_year, caption = nothing)
ribbon = joinpath(RESULTS_REPORT, "population_ribbon_$(seed_year)_$(end_year).png")
_save_results(ribbon, fig_pop)
println("Wrote ", ribbon)

sol_sens = sensitivity(u0, β, μ, share, total, seed_year, end_year)
plot_sensitivity(sol_sens, seed_year, end_year; caption = nothing)
println("Wrote ", joinpath(RESULTS_REPORT, "population_sensitivity.png"))

plot_gardner_comparison(u0, β, μ, share, total)
println("Wrote ", joinpath(RESULTS_REPORT, "gardner_comparison.png"))

pop_full = CSV.read("Data/Clean/population_2010_2025.csv", DataFrame)
seed_2010 = begin
    y = filter(:year => ==(2010), pop_full)
    m = sort(filter(:sex => s -> String(s) == "M", y), :age).population
    f = sort(filter(:sex => s -> String(s) == "F", y), :age).population
    Float64.(vcat(m, f))
end
hindcast(seed_2010, β, μ, share, migration, pop_full;
         figfile = joinpath(RESULTS_REPORT, "population_backtest_ribbon.png"))

# ---- Total M&I projections + figs ---------------------------------------------
result = project_total_mi_water(pop; seed_year = seed_year, end_year = end_year,
                                calib_years = 2020:2024)
water = result.water

dep_plot = DataFrame(year = water.year,
                     total_af_low = water.dep_af_low,
                     total_af_mid = water.dep_af_mid,
                     total_af_high = water.dep_af_high)
plot_water_scenarios(dep_plot;
    seed_year = seed_year, end_year = end_year,
    figfile = joinpath(RESULTS_REPORT, "total_mi_depletion_scenarios.png"),
    ylabel = "Total M&I Depletions (TAF)",
    title = "Utah total M&I depletion projection, base year $(seed_year)–$(end_year)",
    caption = nothing)

build_total_mi_sensitivity(u0, β, μ, share, total, pop;
    seed_year = seed_year, end_year = end_year)
mi_sens = CSV.read("Data/Clean/model/water/total_mi_sensitivity_$(seed_year)_$(end_year).csv", DataFrame)
plot_total_mi_conservation_ribbon(mi_sens;
    figfile = joinpath(RESULTS_REPORT, "total_mi_conservation_ribbon_$(seed_year)_$(end_year).png"))

mi = CSV.read("Data/Clean/utah_statewide_MI_1989_2024.csv", DataFrame)
hy = Int.(mi.Year)
hdep = Float64.(mi.MI_Depletions_acft) ./ 1e3
yrs = water.year
lo, mid, hi = water.dep_af_low ./ 1e3, water.dep_af_mid ./ 1e3, water.dep_af_high ./ 1e3
fig4 = _new_fig()
ax4 = Axis(fig4[1, 1],
           xlabel = "Year",
           ylabel = "Water Depletions (TAF)",
           title = "Statewide M&I depletion: history and population-driven projection")
lines!(ax4, hy, hdep; color = :black, linewidth = 2.2, label = "Historical usage")
band!(ax4, yrs, lo, hi; color = (:steelblue, 0.18))
lines!(ax4, yrs, hi; color = :firebrick, linewidth = 2, label = "High")
lines!(ax4, yrs, mid; color = :steelblue, linewidth = 2.5, label = "Mid (baseline)")
lines!(ax4, yrs, lo; color = :seagreen, linewidth = 2, label = "Low")
vlines!(ax4, seed_year; color = (:gray, 0.55), linestyle = :dash, linewidth = 1.5)
xlims!(ax4, 1989, end_year + 1)
ylims!(ax4, 0, maximum(vcat(hdep, hi)) * 1.12)
axislegend(ax4, position = :lt, framevisible = false, labelsize = _FS_LEGEND - 2)
_save_results(joinpath(RESULTS_REPORT, "total_mi_depletion_history_and_projection.png"), fig4)

plot_total_mi_use_vs_consumptive_hist(; year_start = 1989, year_end = 2024,
    figfile = joinpath(RESULTS_REPORT, "total_mi_use_vs_consumptive_1989_2024.png"))
plot_residential_use_vs_consumptive_hist(;
    figfile = joinpath(RESULTS_REPORT, "residential_use_vs_consumptive_$(HIST_WATER_START)_$(HIST_WATER_END).png"))
plot_statewide_water_accounting(; year_start = 2016, year_end = 2024,
    figfile = joinpath(RESULTS_REPORT, "statewide_water_accounting_2016_2024.png"))

# ---- Companion scripts (M&I backtest + W_net) ---------------------------------
const JULIA = Base.julia_cmd()
for script in ("run_mi_backtest.jl", "run_wnet_forecast.jl", "run_wnet_stress_test.jl")
    println("\n=== Running scripts/$script ===")
    run(`$JULIA --project=$ROOT $(joinpath(ROOT, "scripts", script))`)
end


# Keep only the report figure set.
keep = Set([
    "residential_use_vs_consumptive_2015_2022.png",
    "total_mi_use_vs_consumptive_1989_2024.png",
    "statewide_water_accounting_2016_2024.png",
    "population_ribbon_$(seed_year)_$(end_year).png",
    "gardner_comparison.png",
    "population_backtest_ribbon.png",
    "population_sensitivity.png",
    "total_mi_depletion_history_and_projection.png",
    "total_mi_depletion_scenarios.png",
    "total_mi_conservation_ribbon_$(seed_year)_$(end_year).png",
    "mi_backtest_depletion_2016_2024.png",
    "wnet_statewide_$(seed_year)_$(end_year).png",
    "wnet_stress_test_$(seed_year)_$(end_year).png",
])
for f in readdir(RESULTS_REPORT)
    endswith(f, ".png") || continue
    f in keep || rm(joinpath(RESULTS_REPORT, f); force = true)
end

println("\nResults/report/:")
for f in sort(filter(endswith(".png"), readdir(RESULTS_REPORT)))
    println("  ", joinpath(RESULTS_REPORT, f))
end
