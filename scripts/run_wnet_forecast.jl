# Coupled statewide forecast 2025–2050:
#   W_net = W_Avail − U_M&I − U_Ag − U_GSL
# Units: AFY in the CSV; figure in TAF.
#
# Supply: water_supply_available_2026_2050.csv (Model Outputs.xlsx "Water Supply(Available)")
#   Available yield P10 / P50 / P90, yearly through 2050 (TAF→AF).
#   2025 uses 2026 supply (workbook starts in 2026).
#   W_net = Available − U_M&I(depletions) − U_Ag(depletions) − U_GSL
# Ag: historical min / average / max held constant (Reilly file)
# M&I: population-driven depletion low / mid / high
# GSL: +800 TAF/yr environmental allotment (Strike Team recovery-scale inflow)
#       cite: Great Salt Lake Strike Team data/insights; DWRe M&I report ~770 KAF/yr
#       to reach healthy elevation ≈ 4,198 ft

using CSV, DataFrames, Statistics, CairoMakie, LaTeXStrings

const ROOT = dirname(@__DIR__)
cd(ROOT)

include(joinpath(ROOT, "src/config.jl"))
include(joinpath(ROOT, "src/plot.jl"))

const YEARS = SEED_YEAR:END_YEAR
const SUPPLY_FILE = "Data/Clean/forecast/water_supply_available_2026_2050.csv"
const MI_FILE = "Data/Clean/model/water/total_mi_projections_$(SEED_YEAR)_$(END_YEAR).csv"

mkpath(RESULTS_REPORT)
mkpath("Data/Clean/model/water")

# ---- Agriculture: min / avg / max of historical SUM (AF) ------------------------
# Summary cells in Reilly file: average=2527981, max=2915264, min=2163605
ag_mid = 2_527_981.0
ag_high = 2_915_264.0
ag_low = 2_163_605.0

# Great Salt Lake environmental allotment (AFY): additional inflow scale associated
# with returning the lake toward a healthy elevation (~4,198 ft). Strike Team scenarios
# use ~770–800 KAF/yr; we use 800,000 AFY (see SOURCES.md [S12]).
const U_GSL_AF = 800_000.0

# ---- M&I depletions (AF) --------------------------------------------------------
mi = CSV.read(MI_FILE, DataFrame)
mi = sort(mi, :year)

# ---- Supply: Available through 2050 (TAF → AF) ----------------------------------
sup = CSV.read(SUPPLY_FILE, DataFrame)
# tolerate Year / year
yrcol = hasproperty(sup, :Year) ? :Year : :year
sort!(sup, yrcol)
sup_low_af = Dict(Int(r[yrcol]) => 1000 * Float64(r.Low_P10_TAF) for r in eachrow(sup))
sup_mid_af = Dict(Int(r[yrcol]) => 1000 * Float64(r.Median_P50_TAF) for r in eachrow(sup))
sup_high_af = Dict(Int(r[yrcol]) => 1000 * Float64(r.High_P90_TAF) for r in eachrow(sup))
first_sup = minimum(keys(sup_low_af))   # 2026
last_sup = maximum(keys(sup_low_af))     # 2050

function supply_path(year::Int, which::Symbol)
    y = year < first_sup ? first_sup : year
    haskey(sup_low_af, y) || error("Missing Available supply for year $y")
    which === :low && return sup_low_af[y]
    which === :mid && return sup_mid_af[y]
    return sup_high_af[y]
end

# ---- Build aligned panel --------------------------------------------------------
rows = NamedTuple[]
for y in YEARS
    i = findfirst(==(y), mi.year)
    i === nothing && error("Missing M&I projection for $y")
    # Unrounded file: dep_af_*; rounded: depletions_*_af
    if hasproperty(mi, :dep_af_low)
        u_mi_lo = Float64(mi.dep_af_low[i])
        u_mi_mid = Float64(mi.dep_af_mid[i])
        u_mi_hi = Float64(mi.dep_af_high[i])
    else
        u_mi_lo = Float64(mi.depletions_low_af[i])
        u_mi_mid = Float64(mi.depletions_mid_af[i])
        u_mi_hi = Float64(mi.depletions_high_af[i])
    end

    w_lo = supply_path(y, :low)
    w_mid = supply_path(y, :mid)
    w_hi = supply_path(y, :high)

    # Demand held at mid M&I + mid ag for the dry/median/wet supply fan (Fig 9).
    # Stress/slack keep usage edges for companion scarcity framing.
    dem_mid = u_mi_mid + ag_mid + U_GSL_AF
    wnet_dry = w_lo - dem_mid
    wnet_mid = w_mid - dem_mid
    wnet_wet = w_hi - dem_mid
    wnet_stress = w_lo - u_mi_hi - ag_high - U_GSL_AF
    wnet_slack = w_hi - u_mi_lo - ag_low - U_GSL_AF

    push!(rows, (
        year = y,
        supply_low_af = w_lo,
        supply_mid_af = w_mid,
        supply_high_af = w_hi,
        U_MI_low_af = u_mi_lo,
        U_MI_mid_af = u_mi_mid,
        U_MI_high_af = u_mi_hi,
        U_Ag_low_af = ag_low,
        U_Ag_mid_af = ag_mid,
        U_Ag_high_af = ag_high,
        U_GSL_af = U_GSL_AF,
        W_net_dry_af = wnet_dry,         # P10 supply − mid M&I − mid ag − GSL
        W_net_baseline_af = wnet_mid,    # P50 supply − mid M&I − mid ag − GSL
        W_net_wet_af = wnet_wet,         # P90 supply − mid M&I − mid ag − GSL
        W_net_stress_af = wnet_stress,   # low supply − high MI+Ag − GSL
        W_net_slack_af = wnet_slack,     # high supply − low MI+Ag − GSL
        supply_extended = y < first_sup, # 2025 borrows 2026 supply
    ))
end

out = DataFrame(rows)
out_path = "Data/Clean/model/water/wnet_statewide_$(SEED_YEAR)_$(END_YEAR).csv"
CSV.write(out_path, out)

rounded = DataFrame(
    year = out.year,
    supply_low_af = round.(Int, out.supply_low_af),
    supply_mid_af = round.(Int, out.supply_mid_af),
    supply_high_af = round.(Int, out.supply_high_af),
    U_MI_low_af = round.(Int, out.U_MI_low_af),
    U_MI_mid_af = round.(Int, out.U_MI_mid_af),
    U_MI_high_af = round.(Int, out.U_MI_high_af),
    U_Ag_low_af = round.(Int, out.U_Ag_low_af),
    U_Ag_mid_af = round.(Int, out.U_Ag_mid_af),
    U_Ag_high_af = round.(Int, out.U_Ag_high_af),
    U_GSL_af = round.(Int, out.U_GSL_af),
    W_net_dry_af = round.(Int, out.W_net_dry_af),
    W_net_baseline_af = round.(Int, out.W_net_baseline_af),
    W_net_wet_af = round.(Int, out.W_net_wet_af),
    W_net_stress_af = round.(Int, out.W_net_stress_af),
    W_net_slack_af = round.(Int, out.W_net_slack_af),
)
CSV.write("Data/Clean/model/water/wnet_statewide_$(SEED_YEAR)_$(END_YEAR)_rounded.csv", rounded)

# ---- Figure 9: dry / median / wet supply, mid demand + U_GSL -----------------------
yrs = out.year
to_taf(x) = x ./ 1e3
dry = to_taf(out.W_net_dry_af)
base = to_taf(out.W_net_baseline_af)
wet = to_taf(out.W_net_wet_af)
stress = to_taf(out.W_net_stress_af)
slack = to_taf(out.W_net_slack_af)

fig = Figure(size = (1500, 920), figure_padding = (48, 80, 18, 12))
ax = Axis(fig[1, 1],
          xlabel = "Year",
          ylabel = L"Net water availability $W_{\mathrm{net}}$ (TAF)",
          title = L"$W_{\mathrm{net}} = W_{\mathrm{Avail}} - U_{\mathrm{M\&I}} - U_{\mathrm{Ag}} - U_{\mathrm{GSL}}$ (to 2050)")

hlines!(ax, 0.0; color = (:gray, 0.75), linewidth = 1.6)
band!(ax, yrs, stress, slack; color = (:steelblue, 0.16),
      label = "High/low - low/high envelope")
lines!(ax, yrs, slack; color = :seagreen, linewidth = 2.2,
       label = L"Low demand / high supply (P90 - low M\&I - low ag - $U_{\mathrm{GSL}}$)")
lines!(ax, yrs, base; color = :steelblue, linewidth = 2.8,
       label = L"Baseline / baseline (P50 - mid M\&I - mid ag - $U_{\mathrm{GSL}}$)")
lines!(ax, yrs, stress; color = :firebrick, linewidth = 2.2,
       label = L"High demand / low supply (P10 - high M\&I - high ag - $U_{\mathrm{GSL}}$)")

scarce = stress .< 0
if any(scarce)
    band!(ax, yrs[scarce], stress[scarce], zero.(stress[scarce]);
          color = (:firebrick, 0.28), label = L"Scarcity ($W_{\mathrm{net}} < 0$)")
end

for (v, c) in ((slack[end], :seagreen), (base[end], :steelblue), (stress[end], :firebrick))
    text!(ax, END_YEAR + 0.3, v, text = "$(round(Int, v))",
          color = c, align = (:left, :center), fontsize = _FS_ANNOT)
end
xlims!(ax, SEED_YEAR, END_YEAR + 3)
ylo = min(0.0, minimum(stress) * 1.15)
yhi = maximum(slack) * 1.12
ylims!(ax, ylo, yhi)
Legend(fig[2, 1], ax;
       orientation = :horizontal, framevisible = false, tellheight = true,
       labelsize = _FS_LEGEND - 6, nbanks = 2, halign = :center)
rowgap!(fig.layout, 10)

scarce_yrs = yrs[scarce]
figfile = joinpath(RESULTS_REPORT, "wnet_statewide_$(SEED_YEAR)_$(END_YEAR).png")
_save_results(figfile, fig)

println("Accounting: W_net = Available - M&I dep - Ag dep - U_GSL")
println("Supply file: $(SUPPLY_FILE) (yearly through $last_sup)")
println("Ag depletion constants (AF): low=$(round(Int,ag_low))  mid=$(round(Int,ag_mid))  high=$(round(Int,ag_high))")
println("\nW_net (TAF): high/low | baseline/baseline | low/high")
println("2025: $(round(Int,stress[1]))  $(round(Int,base[1]))  $(round(Int,slack[1]))")
println("2050: $(round(Int,stress[end]))  $(round(Int,base[end]))  $(round(Int,slack[end]))")
println("Mid-demand dry/median/wet 2050 (TAF): $(round(Int,dry[end])) / $(round(Int,base[end])) / $(round(Int,wet[end]))")
println("Min high/low W_net (TAF) = $(round(minimum(stress); digits=1))  in year $(yrs[argmin(stress)])")
if any(scarce)
    println("Scarcity years (high/low < 0): ", collect(scarce_yrs))
else
    println("No scarcity (high/low W_net stays >= 0).")
end
println("Wrote $out_path")
println("Wrote $figfile")
