using CairoMakie, CSV, DataFrames

# Sized for embedding on letter/A4 report pages (readable when ~half-page wide).
# Canvas is ~1100 px; at ~6" print width, ~30 pt ≈ 12 pt on the page.
const _FIG_SIZE = (1200, 740)
const _PX = 2
const _FS = 28          # base fontsize
const _FS_TITLE = 32
const _FS_LABEL = 30
const _FS_TICK = 26
const _FS_LEGEND = 24
const _FS_ANNOT = 26

function _apply_report_theme!()
    set_theme!(Theme(
        fontsize = _FS,
        Axis = (
            titlesize = _FS_TITLE,
            xlabelsize = _FS_LABEL,
            ylabelsize = _FS_LABEL,
            xticklabelsize = _FS_TICK,
            yticklabelsize = _FS_TICK,
            titlefont = :bold,
        ),
        Legend = (labelsize = _FS_LEGEND,),
    ))
end
_apply_report_theme!()

# Generous right pad so end-year ticks (e.g. "2050") fully render; plot axes unchanged.
const _FIG_PAD = (10, 70, 14, 10)  # left, right, bottom, top
const _RIGHT_WHITESPACE_PX = 40     # a little extra white margin after save

function _new_fig(; size = _FIG_SIZE)
    return Figure(size = size, figure_padding = _FIG_PAD)
end

const _PAD_SCRIPT = joinpath(@__DIR__, "..", "scripts", "pad_png_right.py")

function _pad_png_right!(path; pad_px = _RIGHT_WHITESPACE_PX)
    # Append plain white pixels on the right; do not change plot content/axes.
    try
        run(`python3 $_PAD_SCRIPT $path $(pad_px * _PX)`)
    catch
        # If Pillow is unavailable, keep the unpadded file.
    end
    return nothing
end

function _save_results(figfile, fig)
    mkpath(dirname(figfile))
    save(figfile, fig; px_per_unit = _PX)
    _pad_png_right!(figfile)
    return fig
end


function plot_totals(u0, β, μ, share, migration;
                     start_year = SEED_YEAR, end_year = END_YEAR,
                     birth_low = BIRTH_LOW_MULT, mig_high = MIG_HIGH_MULT,
                     caption = nothing)

    years = start_year:end_year
    M_avg = sum(migration.net[end-4:end]) / 5

    # same scenario envelope as save_totals: low = births−20%, high = migration+25%
    totals(b, M) = begin
        sol = run_model(u0, b, μ, share, M, Float64(start_year), Float64(end_year))
        [sum(sol(Float64(y))) for y in years] ./ 1e6
    end

    low  = totals(birth_low .* β, M_avg)
    mid  = totals(β, M_avg)
    high = totals(β, mig_high * M_avg)

    birth_pct = round(Int, 100 * (1 - birth_low))
    mig_pct = round(Int, 100 * (mig_high - 1))

    fig = _new_fig()
    ax = Axis(fig[1, 1],
              xlabel = "Year",
              ylabel = "Total population (millions)",
              title = "Utah population projection, base year $(start_year)–$(end_year)")

    band!(ax, years, low, high, color = (:steelblue, 0.3),
          label = "Envelope: births −$(birth_pct)%  to  migration +$(mig_pct)%")
    lines!(ax, years, mid, color = :steelblue, linewidth = 2,
           label = "Baseline")
    lines!(ax, years, low, color = :seagreen, linewidth = 1.5,
           label = "Low: births −$(birth_pct)%")
    lines!(ax, years, high, color = :firebrick, linewidth = 1.5,
           label = "High: migration +$(mig_pct)%")

    xlims!(ax, start_year, end_year)
    axislegend(ax, position = :lt, framevisible = false, labelsize = _FS_LEGEND)
    return fig
end

"""
Compare Thirsty Utah (migration ±MIG_SPREAD) with Gardner Institute low–baseline–high.
Thirsty Utah drawn in purple so it stands apart from Gardner (firebrick).

Gardner series [S8]: Kem C. Gardner Policy Institute, *Utah 2065: Long-Term
Planning Projection (Vintage 2025)* scenarios — see SOURCES.md.
"""
function plot_gardner_comparison(u0, β, μ, share, M;
                                 seed_year = SEED_YEAR,
                                 start_year = 2030,
                                 end_year = END_YEAR,
                                 spread = MIG_SPREAD,
                                 gardner_file = "Data/Clean/model/pop/gardner_population_$(start_year)_$(end_year).csv",
                                 figfile = joinpath(RESULTS_REPORT, "gardner_comparison.png"))
    years = start_year:end_year
    mig_pct = round(Int, 100 * spread)

    pop_path(Mig) = begin
        sol = run_model(u0, β, μ, share, Mig, Float64(seed_year), Float64(end_year))
        [sum(sol(Float64(y))) for y in years] ./ 1e6
    end
    tu_low  = pop_path((1 - spread) * M)
    tu_mid  = pop_path(M)
    tu_high = pop_path((1 + spread) * M)

    g = CSV.read(gardner_file, DataFrame)
    g_years = Int.(g.Year)
    g_low  = g.Population_Low ./ 1e6
    g_mid  = g.Population_Baseline ./ 1e6
    g_high = g.Population_High ./ 1e6

    fig = _new_fig()
    ax = Axis(fig[1, 1],
              xlabel = "Year",
              ylabel = "Population (millions)",
              title = "Utah population projection, $(start_year)–$(end_year) (model base year $(seed_year))")

    band!(ax, g_years, g_low, g_high; color = (:firebrick, 0.18),
          label = "Gardner Institute (Low–High)")
    band!(ax, years, tu_low, tu_high; color = (:purple, 0.30),
          label = "Thirsty Utah (Migration ±$(mig_pct)%)")
    lines!(ax, g_years, g_mid; color = :firebrick, linewidth = 2,
           label = "Gardner Institute baseline")
    lines!(ax, years, tu_mid; color = :purple, linewidth = 2.5,
           label = "Thirsty Utah baseline")

    xlims!(ax, start_year, end_year)
    axislegend(ax, position = :lt, framevisible = false, labelsize = _FS_LEGEND)
    return _save_results(figfile, fig)
end

"""
Low / mid / high water totals (AFY) envelope. Used for residential or total M&I.
"""
function plot_water_scenarios(water::DataFrame;
                              seed_year = SEED_YEAR, end_year = END_YEAR,
                              figfile = joinpath(RESULTS_REPORT, "residential_water_scenarios.png"),
                              ylabel = "Residential Water Use (TAF)",
                              title = "Utah residential water use projection, base year $(seed_year)–$(end_year)",
                              caption = nothing)
    birth_pct = round(Int, 100 * (1 - BIRTH_LOW_MULT))
    mig_pct = round(Int, 100 * MIG_SPREAD)
    pc_goal_pct = round(Int, 100 * (1 - PC_GOAL_END))
    pc_low_pct = round(Int, 100 * (1 - PC_LOW_END))
    pc_high_pct = round(Int, 100 * (PC_HIGH_END - 1))

    yrs  = water.year
    low  = water.total_af_low  ./ 1e3
    mid  = water.total_af_mid  ./ 1e3
    high = water.total_af_high ./ 1e3

    fig = _new_fig()
    ax  = Axis(fig[1, 1],
               xlabel = "Year",
               ylabel = ylabel,
               title  = title)

    band!(ax, yrs, low, high, color = (:steelblue, 0.18))
    lines!(ax, yrs, high, color = :firebrick, linewidth = 2,
           label = "High: migration +$(mig_pct)%, per-capita use +$(pc_high_pct)% by $(end_year)")
    lines!(ax, yrs, mid,  color = :steelblue, linewidth = 2.5,
           label = "Central: baseline pop, state conservation goal (≈ −$(pc_goal_pct)% per capita)")
    lines!(ax, yrs, low,  color = :seagreen, linewidth = 2,
           label = "Low: births −$(birth_pct)%, per-capita use −$(pc_low_pct)% by $(end_year)")

    for (v, c) in ((high[end], :firebrick), (mid[end], :steelblue), (low[end], :seagreen))
        text!(ax, end_year + 0.3, v, text = "$(round(Int, v))", color = c,
              align = (:left, :center), fontsize = _FS_ANNOT)
    end

    # Extra x room only for the end-of-line "…k" labels printed past 2050.
    xlims!(ax, seed_year, end_year + 3)
    axislegend(ax, position = :lt, framevisible = false, labelsize = _FS_LEGEND)
    return _save_results(figfile, fig)
end

"""
Load historical residential potable + secondary (kAF) with estimated flag.
"""
function _hist_residential_kaf(;
        mi_file = "Data/Clean/water/statewide_MI_use_$(HIST_WATER_START)_$(HIST_WATER_END).csv",
        sec_file = "Data/Clean/water/residential_secondary_$(HIST_WATER_START)_$(HIST_WATER_END).csv")
    use = CSV.read(mi_file, DataFrame)
    sec = CSV.read(sec_file, DataFrame)
    df = sort(innerjoin(select(use, :year, :res_potable_af),
                        select(sec, :year, :res_secondary_af, :estimated),
                        on = :year), :year)
    return (
        yrs = Int.(df.year),
        pot = Float64.(df.res_potable_af) ./ 1e3,
        sec = Float64.(df.res_secondary_af) ./ 1e3,
        est = Bool.(df.estimated),
    )
end

function _draw_hist_diverted!(ax, yrs, pot, sec_k, est)
    rep = .!est
    barplot!(ax, yrs, pot; color = :steelblue, width = 0.7, label = "Residential potable")
    if any(rep)
        barplot!(ax, yrs[rep], (pot .+ sec_k)[rep]; fillto = pot[rep],
                 color = :seagreen, width = 0.7, label = "Residential secondary")
    end
    if any(est)
        barplot!(ax, yrs[est], (pot .+ sec_k)[est]; fillto = pot[est],
                 color = (:seagreen, 0.40), width = 0.7,
                 label = "Secondary (est. from $(HIST_WATER_START)–$(SEC_REPORTED_END) share)")
    end
    return nothing
end

function _draw_hist_consumptive!(ax, yrs, pot, sec_k, est; dep_potable = 0.20, dep_secondary = 0.91)
    pot_dep = dep_potable .* pot
    sec_dep = dep_secondary .* sec_k
    rep = .!est
    barplot!(ax, yrs, pot_dep; color = :steelblue, width = 0.7,
             label = "Potable depletion")
    if any(rep)
        barplot!(ax, yrs[rep], (pot_dep .+ sec_dep)[rep]; fillto = pot_dep[rep],
                 color = :seagreen, width = 0.7,
                 label = "Secondary depletion")
    end
    if any(est)
        barplot!(ax, yrs[est], (pot_dep .+ sec_dep)[est]; fillto = pot_dep[est],
                 color = (:seagreen, 0.40), width = 0.7,
                 label = "Secondary depletion (est. diversion)")
    end
    return pot_dep .+ sec_dep
end

"""
Side-by-side historical diverted use vs consumptive use (shared y-scale).
"""
function plot_residential_use_vs_consumptive_hist(;
        mi_file = "Data/Clean/water/statewide_MI_use_$(HIST_WATER_START)_$(HIST_WATER_END).csv",
        sec_file = "Data/Clean/water/residential_secondary_$(HIST_WATER_START)_$(HIST_WATER_END).csv",
        figfile = joinpath(RESULTS_REPORT, "residential_use_vs_consumptive_$(HIST_WATER_START)_$(HIST_WATER_END).png"),
        dep_potable = 0.20, dep_secondary = 0.91)
    h = _hist_residential_kaf(; mi_file = mi_file, sec_file = sec_file)
    pot_pct = round(Int, 100 * dep_potable)
    sec_pct = round(Int, 100 * dep_secondary)
    tot_use = h.pot .+ h.sec
    tot_dep = dep_potable .* h.pot .+ dep_secondary .* h.sec
    y_top = maximum(tot_use) * 1.55

    fig = Figure(size = (1700, 780), figure_padding = (48, 70, 18, 10))
    ax_a = Axis(fig[1, 1],
                xlabel = "Year",
                ylabel = "Water Diversions (TAF)",
                title = "(a) Diverted residential use, $(HIST_WATER_START)–$(HIST_WATER_END)",
                xticks = h.yrs)
    ax_b = Axis(fig[1, 2],
                xlabel = "Year",
                ylabel = "Water Depletions (TAF)",
                title = "(b) Consumptive use, $(HIST_WATER_START)–$(HIST_WATER_END)",
                xticks = h.yrs)

    _draw_hist_diverted!(ax_a, h.yrs, h.pot, h.sec, h.est)
    _draw_hist_consumptive!(ax_b, h.yrs, h.pot, h.sec, h.est;
                            dep_potable = dep_potable, dep_secondary = dep_secondary)

    for ax in (ax_a, ax_b)
        ylims!(ax, 0, y_top)
        xlims!(ax, first(h.yrs) - 0.6, last(h.yrs) + 0.6)
        axislegend(ax, position = :lt, framevisible = false, labelsize = _FS_LEGEND - 2)
    end

    Label(fig[2, :],
          "Note. Consumptive fractions of diverted use: potable $(pot_pct)% (Utah Division of Water Rights, n.d.); secondary $(sec_pct)% (Utah Division of Water Resources, 2025c).",
          fontsize = _FS_ANNOT - 6, tellheight = true, halign = :left,
          justification = :left, word_wrap = true, padding = (2, 2, 2, 4),
          color = (:gray, 0.95))
    rowgap!(fig.layout, 6)
    return _save_results(figfile, fig)
end

# ---- sensitivity helpers / plots ------------------------------------------------

function _tornado_labels!(ax, y, vals)
    # % labels at the outer tip: right of positive bars, left of negative bars.
    dx = max(0.35, 0.04 * maximum(abs.(vals); init = 1.0))
    for (yi, v) in zip(y, vals)
        sgn = v > 0 ? "+" : ""
        if v >= 0
            text!(ax, v + dx, yi;
                  text = "$sgn$(v)%",
                  align = (:left, :center),
                  fontsize = _FS_ANNOT - 2, color = :black)
        else
            text!(ax, v - dx, yi;
                  text = "$sgn$(v)%",
                  align = (:right, :center),
                  fontsize = _FS_ANNOT - 2, color = :black)
        end
    end
end

function _tornado_fig(; size = (1500, 900))
    # Balanced figure pad; y-tick names still need left margin.
    return Figure(size = size, figure_padding = (155, 155, 22, 14))
end

# Matched ±10% OAT rows (not wider labels that merely contain "10%").
_is_matched_10(name) =
    occursin(r"^(births|deaths|migration|per capita) [+\-−]10%$", String(name))

function _tornado_prep(table, end_year)
    pct_col = Symbol("pct_$end_year")
    hasproperty(table, pct_col) || error("No column $pct_col in sensitivity table")
    df = table[table.scenario .!= "baseline", :]

    # Full tornado: largest |%| at top. Wider cases first, then matched ±10%,
    # each sorted by |effect| (wider shocks dominate, so shape stays tornado-like).
    is10 = _is_matched_10.(df.scenario)
    dfw  = df[.!is10, :]
    df10 = df[is10, :]
    dfw  = dfw[sortperm(abs.(dfw[!, pct_col]), rev = true), :]
    df10 = df10[sortperm(abs.(df10[!, pct_col]), rev = true), :]

    nw, n10 = nrow(dfw), nrow(df10)
    gap = 0.9
    # Top = wider; gap; bottom = matched ±10%
    yw  = collect((n10 + gap + nw):-1.0:(n10 + gap + 1))
    y10 = collect(Float64(n10):-1.0:1.0)
    df = vcat(dfw, df10)
    y = vcat(yw, y10)
    vals = Float64.(df[!, pct_col])
    bar_colors = [v < 0 ? RGBf(0.20, 0.45, 0.70) : RGBf(0.75, 0.22, 0.20) for v in vals]
    sep_y = n10 + gap / 2
    return df, y, vals, bar_colors, sep_y, nw, n10
end

function _draw_tornado!(ax, table, end_year;
                        xlabel = "Percent change relative to baseline")
    df, y, vals, bar_colors, sep_y, nw, n10 = _tornado_prep(table, end_year)
    ax.xlabel = xlabel
    ax.yticks = (y, String.(df.scenario))
    # Reserve space so long labels (e.g. "conservation −35%") are not clipped.
    longest = maximum(length.(String.(df.scenario)); init = 12)
    ax.yticklabelspace = Float64(max(160, 11 * longest))
    ax.xgridvisible = true
    ax.ygridvisible = false
    vlines!(ax, 0.0; color = (:gray, 0.7), linewidth = 1.5)
    barplot!(ax, y, vals; direction = :x, color = bar_colors, width = 0.65)
    _tornado_labels!(ax, y, vals)

    # Symmetric x-limits about 0 (center the zero line).
    m = maximum(abs.(vals); init = 1.0)
    pad = max(3.0, 0.40 * m)   # room for labels above/outside tips
    half = m + pad
    xlims!(ax, -half, half)

    if n10 > 0 && nw > 0
        hlines!(ax, sep_y; color = (:gray, 0.65), linewidth = 1.4, linestyle = :dash)
        # Top-left corner of each section box.
        x_note = -half + 0.04 * (2 * half)
        text!(ax, x_note, maximum(y) + 0.22;
              text = "Wider stress cases", align = (:left, :bottom),
              fontsize = _FS_ANNOT - 4, color = (:gray, 0.9))
        text!(ax, x_note, sep_y - 0.45;
              text = "Matched ±10%", align = (:left, :top),
              fontsize = _FS_ANNOT - 4, color = (:gray, 0.9))
    end
    ylims!(ax, 0.35, maximum(y) + 0.85)
    return nothing
end

function _tornado_legend_elements()
    return (
        [MarkerElement(color = RGBf(0.20, 0.45, 0.70), marker = :rect, markersize = 18),
         MarkerElement(color = RGBf(0.75, 0.22, 0.20), marker = :rect, markersize = 18)],
        ["decrease", "increase"]
    )
end

"""
    plot_sensitivity(result, start_year, end_year)

Tornado diagram: % change in population vs baseline at `end_year`.
"""
function plot_sensitivity(result, start_year, end_year;
                          figfile = joinpath(RESULTS_REPORT, "population_sensitivity.png"),
                          caption = nothing)
    table = result isa NamedTuple ? result.table :
            error("plot_sensitivity expects the NamedTuple from sensitivity()")

    fig = _tornado_fig()
    ax = Axis(fig[1, 1],
              title = "Tornado diagram of $end_year population (base year $start_year)")
    _draw_tornado!(ax, table, end_year;
                   xlabel = "Percent change in population relative to baseline")
    elems, labels = _tornado_legend_elements()
    Legend(fig[2, 1], elems, labels;
           orientation = :horizontal, framevisible = false, tellheight = true,
           labelsize = _FS_LEGEND, halign = :center)
    return _save_results(figfile, fig)
end

"""
Conservation-only ribbon: baseline population × per-capita −35% / goal / +10%.
(No birth or migration shocks — unlike `total_mi_depletion_scenarios.png`.)
Orange fan + legend below (report style option 1).
"""
function plot_total_mi_conservation_ribbon(df::DataFrame;
        figfile = joinpath(RESULTS_REPORT, "total_mi_conservation_ribbon_$(Int(first(df.year)))_$(Int(last(df.year))).png"),
        y_min = 500.0)
    yrs = Int.(df.year)
    seed_year, end_year = first(yrs), last(yrs)
    central = df.central_af ./ 1e3
    lo = df.cons_low_af ./ 1e3
    hi = df.cons_high_af ./ 1e3
    pc_goal_pct = round(100 * (1 - PC_GOAL_END); digits = 1)   # 15.5
    pc_low_pct = round(Int, 100 * (1 - PC_LOW_END))
    pc_high_pct = round(Int, 100 * (PC_HIGH_END - 1))

    fig = Figure(size = (1200, 820), figure_padding = (10, 70, 14, 10))
    ax = Axis(fig[1, 1],
              xlabel = "Year",
              ylabel = "Total M&I Depletions (TAF)",
              title = "Total M&I conservation envelope, $(seed_year)–$(end_year)\n(baseline population held fixed)")
    band!(ax, yrs, lo, hi; color = (:darkorange, 0.30),
          label = "Conservation envelope")
    lines!(ax, yrs, hi; color = :darkorange, linewidth = 2.2,
           label = "High: per-capita +$(pc_high_pct)% by $(end_year)")
    lines!(ax, yrs, central; color = :black, linewidth = 2.6,
           label = "Central: state goal (≈ −$(pc_goal_pct)% per capita)")
    lines!(ax, yrs, lo; color = (:darkorange, 0.90), linewidth = 2.2,
           label = "Low: per-capita −$(pc_low_pct)% by $(end_year)")
    for (v, c) in ((hi[end], :darkorange), (central[end], :black), (lo[end], :darkorange))
        text!(ax, end_year + 0.3, v, text = "$(round(Int, v))",
              color = c, align = (:left, :center), fontsize = _FS_ANNOT)
    end
    xlims!(ax, seed_year, end_year + 3)
    ylims!(ax, y_min, maximum(hi) * 1.12)
    Legend(fig[2, 1], ax;
           orientation = :horizontal, framevisible = false, tellheight = true,
           labelsize = _FS_LEGEND - 4, nbanks = 2, halign = :center)
    rowgap!(fig.layout, 8)
    return _save_results(figfile, fig)
end

# ---- Total M&I figure analogues -------------------------------------------------

"""Load statewide M&I diversions/depletions (kAF) for a year window."""
function _hist_total_mi_kaf(;
        mi_file = "Data/Clean/utah_statewide_MI_1989_2024.csv",
        year_start = HIST_WATER_START, year_end = HIST_WATER_END)
    mi = CSV.read(mi_file, DataFrame)
    yrs = Int.(mi[!, hasproperty(mi, :year) ? :year : :Year])
    div = Float64.(mi[!, hasproperty(mi, :mi_diversions_af) ? :mi_diversions_af : :MI_Diversions_acft]) ./ 1e3
    dep = Float64.(mi[!, hasproperty(mi, :mi_depletions_af) ? :mi_depletions_af : :MI_Depletions_acft]) ./ 1e3
    keep = (yrs .>= year_start) .& (yrs .<= year_end)
    return (yrs = yrs[keep], div = div[keep], dep = dep[keep])
end

"""Sparse year ticks so long windows (e.g. 1989–2024) don't overlap labels."""
function _year_xticks(yrs; max_labels = 8)
    yrs = collect(Int, yrs)
    n = length(yrs)
    n == 0 && return (Int[], String[])
    n <= max_labels && return (yrs, string.(yrs))
    step = max(1, Int(ceil((last(yrs) - first(yrs)) / (max_labels - 1))))
    # Prefer round steps (5/10) when the span is long.
    if step > 5
        step = 5 * Int(ceil(step / 5))
    end
    ticks = collect(first(yrs):step:last(yrs))
    if last(ticks) != last(yrs)
        # Avoid 2019+2024-style collisions: replace last grid tick if end is close.
        if length(ticks) > 1 && (last(yrs) - last(ticks)) < 0.65 * step
            ticks[end] = last(yrs)
        else
            push!(ticks, last(yrs))
        end
    end
    return (ticks, string.(ticks))
end

function plot_total_mi_use_vs_consumptive_hist(;
        year_start = HIST_WATER_START, year_end = HIST_WATER_END,
        figfile = joinpath(RESULTS_REPORT, "total_mi_use_vs_consumptive_$(year_start)_$(year_end).png"))
    h = _hist_total_mi_kaf(; year_start = year_start, year_end = year_end)
    long = length(h.yrs) > 12
    xt, xl = _year_xticks(h.yrs; max_labels = long ? 5 : 8)
    y_top = maximum(h.div) * 1.18
    fig = Figure(size = (1700, 780), figure_padding = (48, 70, 28, 10))
    ax_a = Axis(fig[1, 1], xlabel = "Year", ylabel = "Water Diversions (TAF)",
                title = "(a) Diverted total M&I, $(year_start)–$(year_end)",
                xticks = (xt, xl))
    ax_b = Axis(fig[1, 2], xlabel = "Year", ylabel = "Water Depletions (TAF)",
                title = "(b) Consumptive total M&I, $(year_start)–$(year_end)",
                xticks = (xt, xl))
    if long
        # Lines for long windows — dense bars force overlapping year labels.
        lines!(ax_a, h.yrs, h.div; color = :steelblue, linewidth = 2.5, label = "Diversions")
        scatter!(ax_a, h.yrs, h.div; color = :steelblue, markersize = 6)
        lines!(ax_b, h.yrs, h.dep; color = :firebrick, linewidth = 2.5, label = "Depletions")
        scatter!(ax_b, h.yrs, h.dep; color = :firebrick, markersize = 6)
    else
        barplot!(ax_a, h.yrs, h.div; color = :steelblue, width = 0.7, label = "Diversions")
        barplot!(ax_b, h.yrs, h.dep; color = :firebrick, width = 0.7, label = "Depletions")
    end
    for ax in (ax_a, ax_b)
        ylims!(ax, 0, y_top)
        xlims!(ax, first(h.yrs) - 0.6, last(h.yrs) + 0.6)
        ax.xticklabelsize = long ? 18 : _FS_TICK
        axislegend(ax, position = :lt, framevisible = false, labelsize = _FS_LEGEND - 2)
    end
    return _save_results(figfile, fig)
end

"""
Statewide accounting: M&I and agriculture diversions stacked as depletion + return flow.
Utah-only Water Budget extract (`utah_statewide_accounting_1989_2024.csv`).
"""
function plot_statewide_water_accounting(;
        year_start = 2016, year_end = 2024,
        infile = "Data/Clean/utah_statewide_accounting_1989_2024.csv",
        figfile = joinpath(RESULTS_REPORT, "statewide_water_accounting_$(year_start)_$(year_end).png"))
    df = CSV.read(infile, DataFrame)
    keep = (df.Year .>= year_start) .& (df.Year .<= year_end)
    d = df[keep, :]
    yrs = Int.(d.Year)
    mi_dep = Float64.(d.MI_Depletions_acft) ./ 1e3
    mi_ret = Float64.(d.MI_Return_acft) ./ 1e3
    mi_div = Float64.(d.MI_Diversions_acft) ./ 1e3
    ag_dep = Float64.(d.Ag_Depletions_acft) ./ 1e3
    ag_ret = Float64.(d.Ag_Return_acft) ./ 1e3
    ag_div = Float64.(d.Ag_Diversions_acft) ./ 1e3
    xt, xl = _year_xticks(yrs; max_labels = 9)

    fig = Figure(size = (1700, 820), figure_padding = (48, 70, 18, 10))
    ax_a = Axis(fig[1, 1],
                xlabel = "Year",
                ylabel = "Water Diversions (TAF)",
                title = "(a) M&I diversions: depletion and return flow",
                xticks = (xt, xl))
    ax_b = Axis(fig[1, 2],
                xlabel = "Year",
                ylabel = "Water Diversions (TAF)",
                title = "(b) Agricultural diversions: depletion and return flow",
                xticks = (xt, xl))

    band!(ax_a, yrs, zero.(mi_dep), mi_dep; color = (:firebrick, 0.55), label = "Depletion")
    band!(ax_a, yrs, mi_dep, mi_div; color = (:steelblue, 0.40), label = "Return flow")
    lines!(ax_a, yrs, mi_div; color = :steelblue, linewidth = 2.4, label = "Diversions")

    band!(ax_b, yrs, zero.(ag_dep), ag_dep; color = (:firebrick, 0.55), label = "Depletion")
    band!(ax_b, yrs, ag_dep, ag_div; color = (:steelblue, 0.40), label = "Return flow")
    lines!(ax_b, yrs, ag_div; color = :steelblue, linewidth = 2.4, label = "Diversions")

    ylims!(ax_a, 0, maximum(mi_div) * 1.22)
    ylims!(ax_b, 0, maximum(ag_div) * 1.18)
    for ax in (ax_a, ax_b)
        xlims!(ax, first(yrs) - 0.4, last(yrs) + 0.4)
        axislegend(ax, position = :lt, framevisible = false, labelsize = _FS_LEGEND - 2)
    end
    colgap!(fig.layout, 28)
    return _save_results(figfile, fig)
end

