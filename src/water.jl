# thirsty utah residential potable, secondary, predictions based on population projections
# Sources: [S1] DWRe M&I water use; [S7] regional conservation goals — see SOURCES.md

# project_residential_water.


using CSV, DataFrames, Statistics

function residential_per_capita_af()
    use = CSV.read("Data/Clean/water/statewide_MI_use_$(HIST_WATER_START)_$(HIST_WATER_END).csv", DataFrame)
    hist_pop = CSV.read("Data/Clean/aggregate_pop_$(HIST_WATER_START)_$(HIST_WATER_END).csv", DataFrame)
    df = innerjoin(use, hist_pop, on = :year)

    sec_path = "Data/Clean/water/residential_secondary_$(HIST_WATER_START)_$(HIST_WATER_END).csv"
    isfile(sec_path) || error("Missing $sec_path")
    secondary_af = CSV.read(sec_path, DataFrame)

    df = leftjoin(df, select(secondary_af, :year, :res_secondary_af, :estimated), on = :year)
    sort!(df, :year)
    select!(df, Not(:estimated))
    # find average per-capita use for each year (acre-feet)
    pc_2021_potable = df.res_potable_af[df.year .== 2021][1] / df.population[df.year .== 2021][1]
    pc_2022_potable = df.res_potable_af[df.year .== 2022][1] / df.population[df.year .== 2022][1]
    pc_2021_secondary = df.res_secondary_af[df.year .== 2021][1] / df.population[df.year .== 2021][1]
    pc_2022_secondary = df.res_secondary_af[df.year .== 2022][1] / df.population[df.year .== 2022][1]

    res_potable_afpc   = (pc_2021_potable   + pc_2022_potable) / 2
    res_secondary_afpc = (pc_2021_secondary + pc_2022_secondary) / 2
    return res_potable_afpc, res_secondary_afpc
end

## actually run the model for water usage in acre-feet per year, based on population projections and per-capita use
# pop should have year, low, mid, high (people), e.g. from save_totals
function project_residential_water(
    pop::DataFrame;
    seed_year = Int(first(pop.year)),
    end_year = Int(last(pop.year)),
    outfile = "Data/Clean/model/water_usage_projections_$(seed_year)_$(end_year).csv",
    ind_outfile = "Data/Clean/model/water/ind_residential_totals_$(seed_year)_$(end_year).csv",
)
    res_potable_afpc, res_secondary_afpc = residential_per_capita_af()

    # population projections in raw people for high, mid, low scenarios
    P_low, P_base, P_high = pop.low, pop.mid, pop.high
    years = pop.year

    # Population envelope from save_totals: low = births −20%, high = migration +25%.
    # Couple with per-capita paths: low use, mid = state goal, high use.
    horizon = end_year - seed_year
    t = years .- seed_year
    low_pc = (PC_LOW_END^(1 / horizon)) .^ t   # strong conservation by end_year
    # [S7] mid path: remaining gap to 2019-report 2050 level (PC_GOAL_END ≈ 0.845)
    # https://water.utah.gov/wp-content/uploads/2019/12/Regional-Water-Conservation-Goals-Report-Final.pdf
    goal_pc = (PC_GOAL_END^(1 / horizon)) .^ t
    high_pc = (PC_HIGH_END^(1 / horizon)) .^ t # rising use by end_year

    water = DataFrame(year = years,
                      potable_af_low = res_potable_afpc .* P_low .* low_pc,
                      potable_af_mid = res_potable_afpc .* P_base .* goal_pc,
                      potable_af_high = res_potable_afpc .* P_high .* high_pc,
                      secondary_af_low = res_secondary_afpc .* P_low .* low_pc,
                      secondary_af_mid = res_secondary_afpc .* P_base .* goal_pc,
                      secondary_af_high = res_secondary_afpc .* P_high .* high_pc)

    water.total_af_low = water.potable_af_low .+ water.secondary_af_low
    water.total_af_mid = water.potable_af_mid .+ water.secondary_af_mid
    water.total_af_high = water.potable_af_high .+ water.secondary_af_high

    # Keep existing model CSVs; uncomment to refresh.
    # CSV.write(outfile, water)
    # res_out = DataFrame(year = water.year,
    #                     res_low_af  = round.(Int, water.total_af_low),
    #                     res_base_af = round.(Int, water.total_af_mid),
    #                     res_high_af = round.(Int, water.total_af_high))
    # mkpath(dirname(ind_outfile))
    # CSV.write(ind_outfile, res_out)

    return water
end

"""
Independent sensitivity fans for residential water (thousand AF later in the plot):
  - conservation band: baseline population × per-capita path −35% … +10%
  - migration band: population with migration ±MIG_SPREAD × state-goal per-capita
  - central: baseline population × state-goal per-capita
"""
function build_residential_sensitivity(u0, β, μ, share, M, pop::DataFrame;
                                       seed_year = Int(first(pop.year)),
                                       end_year = Int(last(pop.year)),
                                       spread = MIG_SPREAD,
                                       afpc = nothing,
                                       outfile = "Data/Clean/model/water/residential_sensitivity_$(seed_year)_$(end_year).csv")
    if afpc === nothing
        pot_afpc, sec_afpc = residential_per_capita_af()
        afpc = pot_afpc + sec_afpc
    end
    years = seed_year:end_year
    horizon = end_year - seed_year
    t = collect(years) .- seed_year

    goal_pc = (PC_GOAL_END^(1 / horizon)) .^ t
    low_pc  = (PC_LOW_END^(1 / horizon)) .^ t
    high_pc = (PC_HIGH_END^(1 / horizon)) .^ t

    P_mid = Float64.(pop.mid)
    pop_path(Mig) = begin
        sol = run_model(u0, β, μ, share, Mig, Float64(seed_year), Float64(end_year))
        [sum(sol(Float64(y))) for y in years]
    end
    P_mlow  = pop_path((1 - spread) * M)
    P_mhigh = pop_path((1 + spread) * M)

    out = DataFrame(
        year = collect(years),
        central_af = afpc .* P_mid .* goal_pc,
        cons_low_af = afpc .* P_mid .* low_pc,
        cons_high_af = afpc .* P_mid .* high_pc,
        mig_low_af = afpc .* P_mlow .* goal_pc,
        mig_high_af = afpc .* P_mhigh .* goal_pc,
    )
    mkpath(dirname(outfile))
    CSV.write(outfile, out)
    return out
end

"""Fan sensitivity for total statewide M&I depletions (same structure as residential)."""
function build_total_mi_sensitivity(u0, β, μ, share, M, pop::DataFrame;
                                    seed_year = Int(first(pop.year)),
                                    end_year = Int(last(pop.year)),
                                    spread = MIG_SPREAD,
                                    outfile = "Data/Clean/model/water/total_mi_sensitivity_$(seed_year)_$(end_year).csv")
    pc = total_mi_per_capita_af()
    # Depletion AF/person = diversion AF/person × calib-window mean depletion fraction
    afpc = pc.div_afpc * pc.dep_frac
    return build_residential_sensitivity(u0, β, μ, share, M, pop;
        seed_year = seed_year, end_year = end_year, spread = spread,
        afpc = afpc, outfile = outfile)
end

# ---- Total statewide M&I (diversions; not residential subcomponents) ------------

"""
Statewide M&I diversion AF/person and mean depletion fraction over `calib_years`.
Default: most recent 5 years with both M&I and Census pop (2020–2024).
Uses `utah_statewide_MI_1989_2024.csv` + yearly totals from `population_2010_2025.csv`.
"""
function total_mi_per_capita_af(;
        mi_file = "Data/Clean/utah_statewide_MI_1989_2024.csv",
        pop_file = "Data/Clean/population_2010_2025.csv",
        calib_years = 2020:2024)
    mi = CSV.read(mi_file, DataFrame)
    pop_raw = CSV.read(pop_file, DataFrame)
    pop = combine(groupby(pop_raw, :year), :population => sum => :population)
    # Statewide extract columns: Year, MI_Diversions_acft, MI_Depletions_acft, Depletion_fraction
    mi_n = DataFrame(
        year = Int.(mi[!, hasproperty(mi, :year) ? :year : :Year]),
        mi_diversions_af = Float64.(mi[!, hasproperty(mi, :mi_diversions_af) ? :mi_diversions_af : :MI_Diversions_acft]),
        mi_depletions_af = Float64.(mi[!, hasproperty(mi, :mi_depletions_af) ? :mi_depletions_af : :MI_Depletions_acft]),
        depletion_fraction = Float64.(mi[!, hasproperty(mi, :depletion_fraction) ? :depletion_fraction : :Depletion_fraction]),
    )

    df = innerjoin(mi_n, pop, on = :year)
    years = collect(calib_years)
    calib = filter(r -> r.year in years, df)
    nrow(calib) == length(years) ||
        error("Need population + M&I for calib years $years; found $(sort(calib.year))")

    div_afpc = mean(calib.mi_diversions_af ./ calib.population)
    dep_frac = mean(calib.depletion_fraction)
    return (div_afpc = div_afpc, dep_frac = dep_frac, calib = calib, calib_years = years)
end

"""
Project total statewide M&I diversions (AFY) with the same pop × per-capita envelope
as residential: low = births−20% × PC−35%, mid = baseline × goal, high = mig+25% × PC+10%.
Depletions = diversions × calib-window mean depletion fraction (default 2020–2024).
"""
function project_total_mi_water(
    pop::DataFrame;
    seed_year = Int(first(pop.year)),
    end_year = Int(last(pop.year)),
    outfile = "Data/Clean/model/water/total_mi_projections_$(seed_year)_$(end_year).csv",
    calib_years = 2020:2024,
)
    pc = total_mi_per_capita_af(; calib_years = calib_years)
    div_afpc, dep_frac = pc.div_afpc, pc.dep_frac

    P_low, P_base, P_high = pop.low, pop.mid, pop.high
    years = pop.year
    horizon = end_year - seed_year
    t = years .- seed_year
    low_pc = (PC_LOW_END^(1 / horizon)) .^ t
    goal_pc = (PC_GOAL_END^(1 / horizon)) .^ t
    high_pc = (PC_HIGH_END^(1 / horizon)) .^ t

    water = DataFrame(year = years,
                      total_af_low = div_afpc .* P_low .* low_pc,
                      total_af_mid = div_afpc .* P_base .* goal_pc,
                      total_af_high = div_afpc .* P_high .* high_pc)
    water.dep_af_low = dep_frac .* water.total_af_low
    water.dep_af_mid = dep_frac .* water.total_af_mid
    water.dep_af_high = dep_frac .* water.total_af_high

    mkpath(dirname(outfile))
    CSV.write(outfile, water)
    return (water = water, div_afpc = div_afpc, dep_frac = dep_frac, calib = pc.calib)
end

