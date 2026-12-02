# Explicit water stress test figure for the report:
#   W_net = Available(P10) − high M&I dep − high Ag dep − U_GSL
# with U_GSL = 800 TAF/yr healthy-lake allotment (Strike Team recovery scale
# toward ≈ 4,198 ft). Panel A: leftover path. Panel B: budget under stress.
# Legends live in a boxed strip under the plots (not over the series).

using CSV, DataFrames, CairoMakie, LaTeXStrings

const ROOT = dirname(@__DIR__)
cd(ROOT)

include(joinpath(ROOT, "src/config.jl"))
include(joinpath(ROOT, "src/plot.jl"))

const IN = "Data/Clean/model/water/wnet_statewide_$(SEED_YEAR)_$(END_YEAR).csv"
isfile(IN) || error("Missing $IN — run scripts/run_wnet_forecast.jl first")

out = CSV.read(IN, DataFrame)
sort!(out, :year)
yrs = out.year
to_taf(x) = x ./ 1e3

supply = to_taf(out.supply_low_af)
u_mi = to_taf(out.U_MI_high_af)
u_ag = to_taf(out.U_Ag_high_af)
u_gsl = to_taf(out.U_GSL_af)
wnet = to_taf(out.W_net_stress_af)
demand = u_mi .+ u_ag .+ u_gsl

scarce = wnet .< 0
scarce_yrs = yrs[scarce]

fig = Figure(size = (1500, 1180), figure_padding = (48, 72, 28, 16))

# ---- Panel A: W_net stress path -------------------------------------------------
ax1 = Axis(fig[1, 1],
           xlabel = "",
           ylabel = L"$W_{\mathrm{net}}$ (TAF)",
           title = "Water stress test: high usage, low supply, healthy-lake allotment")
hlines!(ax1, 0.0; color = (:gray, 0.8), linewidth = 1.8)
l_wnet = lines!(ax1, yrs, wnet; color = :firebrick, linewidth = 3.2)
b_scarce = if any(scarce)
    band!(ax1, yrs[scarce], wnet[scarce], zero.(wnet[scarce]); color = (:firebrick, 0.35))
else
    nothing
end
text!(ax1, END_YEAR + 0.25, wnet[end], text = "$(round(Int, wnet[end]))",
      color = :firebrick, align = (:left, :center), fontsize = _FS_ANNOT)
xlims!(ax1, SEED_YEAR, END_YEAR + 3)
ylo = min(0.0, minimum(wnet) * 1.25)
yhi = max(50.0, maximum(wnet) * 1.35)
ylims!(ax1, ylo, yhi)
hidexdecorations!(ax1, grid = false)

# ---- Panel B: stress budget -----------------------------------------------------
ax2 = Axis(fig[2, 1],
           xlabel = "Year",
           ylabel = "Water Volume (TAF)",
           title = "Stress-case water budget")

b_ag = band!(ax2, yrs, zero.(u_ag), u_ag; color = (:darkolivegreen, 0.55))
b_mi = band!(ax2, yrs, u_ag, u_ag .+ u_mi; color = (:steelblue, 0.55))
b_gsl = band!(ax2, yrs, u_ag .+ u_mi, demand; color = (:goldenrod, 0.65))
l_sup = lines!(ax2, yrs, supply; color = :firebrick, linewidth = 3.0)
l_tot = lines!(ax2, yrs, demand; color = :gray20, linewidth = 1.6, linestyle = :dash)

xlims!(ax2, SEED_YEAR, END_YEAR + 1)
ylims!(ax2, 0, maximum(vcat(supply, demand)) * 1.12)

# ---- Boxed legend strip under both panels (keeps symbols off the series) --------
leg_elems = Any[l_wnet]
leg_labs = Any[L"$W_{\mathrm{net}}$ (stress leftover)"]
if b_scarce !== nothing
    push!(leg_elems, b_scarce)
    push!(leg_labs, L"Scarcity ($W_{\mathrm{net}} < 0$)")
end
append!(leg_elems, [b_ag, b_mi, b_gsl, l_sup, l_tot])
append!(leg_labs, [
    "High ag depletion",
    "High M&I depletion",
    L"Healthy-lake allotment $U_{\mathrm{GSL}}$ (800 TAF)",
    "Available low (P10)",
    L"Depletion claim (M\&I + ag + $U_{\mathrm{GSL}}$)",
])

Legend(fig[3, 1], leg_elems, leg_labs;
       orientation = :horizontal,
       nbanks = 2,
       framevisible = true,
       framecolor = (:gray50, 0.85),
       labelsize = _FS_LEGEND - 6,
       tellheight = true,
       tellwidth = false,
      halign = :center,
       padding = (14, 14, 10, 10),
       rowgap = 6,
       colgap = 18)

rowgap!(fig.layout, 1, 14)
rowgap!(fig.layout, 2, 20)

outfile = joinpath(RESULTS_REPORT, "wnet_stress_test_$(SEED_YEAR)_$(END_YEAR).png")
_save_results(outfile, fig)

println("Stress W_net 2025 = $(round(Int, wnet[1])) TAF")
println("Stress W_net 2050 = $(round(Int, wnet[end])) TAF")
println("Min stress W_net = $(round(minimum(wnet); digits=1)) TAF in $(yrs[argmin(wnet)])")
println(isempty(scarce_yrs) ? "No scarcity." : "Scarcity years: $(collect(scarce_yrs))")
println("Wrote $outfile")
