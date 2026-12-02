# Population-driven M&I depletion hindcast vs Water Budget observations.
# Style matched to population backtest_ribbon: model line + observed points,
# dashed marker at 2020 (start of AF/person input window). Metrics for
# 2016–2019 (before input data) still written for Table 5.

using CSV, DataFrames, Statistics, CairoMakie

const ROOT = dirname(@__DIR__)
cd(ROOT)

include(joinpath(ROOT, "src/config.jl"))
include(joinpath(ROOT, "src/helpers.jl"))
include(joinpath(ROOT, "src/plot.jl"))
include(joinpath(ROOT, "src/water.jl"))

const BT_START = 2016
const BT_END = 2024
const DATA_START = 2020          # earliest year used for AF/person calib
const CALIB_YEARS = 2020:2024
const OOS_YEARS = BT_START:(DATA_START - 1)   # 2016–2019

mkpath(RESULTS_REPORT)
mkpath("Data/Clean/model/water")

pc = total_mi_per_capita_af(; calib_years = CALIB_YEARS)
div_afpc, dep_frac = pc.div_afpc, pc.dep_frac
dep_afpc = div_afpc * dep_frac

mi = CSV.read("Data/Clean/utah_statewide_MI_1989_2024.csv", DataFrame)
pop_raw = CSV.read("Data/Clean/population_2010_2025.csv", DataFrame)
pop = combine(groupby(pop_raw, :year), :population => sum => :population)
mi_n = DataFrame(
    year = Int.(mi.Year),
    observed_dep_af = Float64.(mi.MI_Depletions_acft),
    observed_div_af = Float64.(mi.MI_Diversions_acft),
)
df = sort(innerjoin(mi_n, pop, on = :year), :year)
df = filter(r -> BT_START <= r.year <= BT_END, df)

# Hindcast: fixed calib intensity × Census pop (no φ path before 2025).
# Envelope: same per-capita low/high multipliers as the forward scenarios.
pop_f = Float64.(df.population)
df.predicted_dep_af = dep_afpc .* pop_f
df.predicted_dep_low_af = (dep_afpc * PC_LOW_END) .* pop_f
df.predicted_dep_high_af = (dep_afpc * PC_HIGH_END) .* pop_f
df.predicted_div_af = div_afpc .* pop_f
df.error_af = df.predicted_dep_af .- df.observed_dep_af
df.pct_error = 100 .* df.error_af ./ df.observed_dep_af
df.in_band = (df.observed_dep_af .>= df.predicted_dep_low_af) .&
             (df.observed_dep_af .<= df.predicted_dep_high_af)
df.in_sample = df.year .>= DATA_START

function _metrics(sub::DataFrame)
    n = nrow(sub)
    n == 0 && return (rmse = missing, mape = missing, mean_pct = missing, n = 0)
    rmse = sqrt(mean(sub.error_af .^ 2))
    mape = mean(abs.(sub.pct_error))
    mean_pct = mean(sub.pct_error)
    return (rmse = rmse, mape = mape, mean_pct = mean_pct, n = n)
end

oos = filter(r -> !r.in_sample, df)
ins = filter(r -> r.in_sample, df)
m_oos = _metrics(oos)
m_ins = _metrics(ins)   # reported in console only — not Table 5

# ---- Table 5: out-of-sample only ------------------------------------------------
table5 = DataFrame(
    model = ["Population-driven aggregate", "Linear trend (pending)"],
    window = fill("$(first(OOS_YEARS))–$(last(OOS_YEARS)) (out-of-sample)", 2),
    n_years = Union{Int, Missing}[m_oos.n, missing],
    RMSE_af = Union{Float64, Missing}[round(m_oos.rmse; digits = 1), missing],
    RMSE_TAF = Union{Float64, Missing}[round(m_oos.rmse / 1e3; digits = 2), missing],
    MAPE_pct = Union{Float64, Missing}[round(m_oos.mape; digits = 2), missing],
    mean_pct_error = Union{Float64, Missing}[round(m_oos.mean_pct; digits = 2), missing],
)

CSV.write("Data/Clean/model/water/mi_backtest_table5_oos_$(first(OOS_YEARS))_$(last(OOS_YEARS)).csv", table5)
CSV.write("Data/Clean/model/water/mi_backtest_yearly_$(BT_START)_$(BT_END).csv", df)

# ---- Figure (population hindcast style + per-capita envelope) --------------------
yrs = Int.(df.year)
obs = df.observed_dep_af ./ 1e3
pred = df.predicted_dep_af ./ 1e3
lo = df.predicted_dep_low_af ./ 1e3
hi = df.predicted_dep_high_af ./ 1e3
pc_low_pct = round(Int, 100 * (1 - PC_LOW_END))
pc_high_pct = round(Int, 100 * (PC_HIGH_END - 1))
xticks = collect(BT_START:BT_END)

fig = Figure(size = (1200, 740), figure_padding = (10, 70, 14, 10))
ax = Axis(fig[1, 1],
          xlabel = "Year",
          ylabel = "M&I Depletions (TAF)",
          title = "Hindcast from $(BT_START): model vs DWRe",
          titlesize = 32, xlabelsize = 30, ylabelsize = 30,
          xticklabelsize = 26, yticklabelsize = 26,
          xticks = (xticks, string.(xticks)))

band!(ax, yrs, lo, hi; color = (:steelblue, 0.3),
      label = "Model (per-capita −$(pc_low_pct)% … +$(pc_high_pct)%)")
lines!(ax, yrs, pred; color = :steelblue, linewidth = 2.5, label = "Model")
scatter!(ax, yrs, obs; color = :black, markersize = 14, label = "DWRe estimate")

vlines!(ax, DATA_START; color = (:gray40, 0.95), linestyle = :dash, linewidth = 2.2)
text!(ax, DATA_START + 0.15, maximum(hi) * 0.98;
      text = "model input data\n(from $(DATA_START))",
      align = (:left, :top), fontsize = 18, color = (:gray40, 0.95))

xlims!(ax, BT_START, BT_END)
ylims!(ax, 0, maximum(vcat(obs, hi)) * 1.12)
axislegend(ax, position = :lt, framevisible = false, labelsize = 24)

figfile = joinpath(RESULTS_REPORT, "mi_backtest_depletion_$(BT_START)_$(BT_END).png")
mkpath(dirname(figfile))
save(figfile, fig; px_per_unit = 2)
pad_script = joinpath(ROOT, "scripts", "pad_png_right.py")
try
    run(`python3 $pad_script $figfile 180`)
catch
end

println("=== Calibration ($(DATA_START)–$(last(CALIB_YEARS))) ===")
println("  div AF/person = ", round(div_afpc; digits = 4),
        "  dep frac = ", round(dep_frac; digits = 3),
        "  dep AF/person = ", round(dep_afpc; digits = 4))
println("\n=== Table 5 (OUT-OF-SAMPLE $(first(OOS_YEARS))–$(last(OOS_YEARS)) only) ===")
println(table5)
println("\n(In-sample $(DATA_START)–$(BT_END) for reference — NOT in Table 5: ",
        "RMSE=$(round(m_ins.rmse/1e3; digits=2)) TAF  MAPE=$(round(m_ins.mape; digits=2))%  ",
        "mean % err=$(round(m_ins.mean_pct; digits=2))%)")
n_oos_band = count(oos.in_band)
n_all_band = count(df.in_band)
println("\nEnvelope containment (per-capita −$(pc_low_pct)% … +$(pc_high_pct)%):")
println("  OOS $(first(OOS_YEARS))–$(last(OOS_YEARS)): $n_oos_band / $(nrow(oos)) years inside band")
println("  Full $(BT_START)–$(BT_END): $n_all_band / $(nrow(df)) years inside band")
println("Wrote Data/Clean/model/water/mi_backtest_table5_oos_$(first(OOS_YEARS))_$(last(OOS_YEARS)).csv")
println("Wrote Data/Clean/model/water/mi_backtest_yearly_$(BT_START)_$(BT_END).csv")
println("Wrote $figfile")
