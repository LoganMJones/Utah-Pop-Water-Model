# horizon constants (no-op if main already included src/config.jl)
if !@isdefined(SEED_YEAR)
    include(joinpath(@__DIR__, "config.jl"))
end

# helper to prevent indexing errors
function index(sex, age)
    if sex == "M"
        return age + 1  # Male cohorts are indexed from 1 to 86
    else 
        return age + 86 + 1  # Female cohorts are indexed from 87 to 172
    end
end

## seed population as a vector using our indexing scheme [males, females] by cohort
# Clean file from [S3] (see SOURCES.md).
function get_seed_population(year)
    population = CSV.read("Data/Clean/population.csv", DataFrame)
    seed_pop = filter(row -> row.year == year, population)

    males = sort(filter(row -> row.sex == "M", seed_pop), :age)
    females = sort(filter(row -> row.sex == "F", seed_pop), :age)

    return vcat(males.population, females.population) # returns a vector of populations by cohort, sex)
end


function get_β() # return a vector of the birth rates by cohort
    # Clean file from [S4] CDC WONDER natality (2022–2024 rates used below).
    fertility = CSV.read("Data/Clean/fertility.csv", DataFrame)
    β = zeros(86)
    for row in eachrow(fertility)
        if row.year >= 2022 && row.year <= 2024
            start = parse(Int, row.age_group[1:2])     # "25-29 years" -> 25
            for age in start:start+4                   # 25, 26, 27, 28, 29
                β[age + 1] = β[age + 1] + row.rate / 3
            end
        end
    end
    return β # β aka the birth rates by cohort
end

function get_μ() # return a vector of the death rates by cohort
    # Clean file from [S5] NCHS U.S. State Life Tables, 2022 (NVSR 74-12).
    survival = CSV.read("Data/Clean/survival.csv", DataFrame)
    mortality = zeros(172)
    for row in eachrow(survival)
        i = index(row.sex, row.age)
        mortality[i] = -log(row.survival) # convert survival to mortality
    end
    return mortality # μ aka the death rates by cohort
end

function get_migration_share() # return a vector of the migration share by cohort
    # Age–sex shares from residual method ([S3]+[S5]+[S6]).
    profile = CSV.read("Data/Clean/migration_profile.csv", DataFrame)

    migration_share = zeros(172)
    for row in eachrow(profile)
        migration_share[index(row.sex, row.age)] = row.share
    end
    return migration_share # aka the migration share by cohort
end

## average net migrants per year from start_year to end_year
# Clean file from [S6] Census Vintage 2025 components of change (NST-EST2025-ALLDATA).
function get_avg_migration(start_year, end_year)
    migration = CSV.read("Data/Clean/migration.csv", DataFrame)
    data_start = minimum(migration.year)
    data_end = maximum(migration.year)

    if start_year < data_start || end_year > data_end # prevent out of bounds 0 avg
        error("Migration data only available for $data_start - $data_end; got $start_year - $end_year")
    end

    rows = filter(row -> start_year <= row.year <= end_year, migration)
    return sum(rows.net) / nrow(rows)
end

function hindcast(seed, β, μ, share, migration, full;
                  start_year = HINDCAST_START_YEAR, end_year = SEED_YEAR, spread = MIG_SPREAD,
                  figfile = joinpath(RESULTS_REPORT, "population_backtest_ribbon.png"))

    years = start_year:end_year
    M_avg  = sum(migration.net[end-4:end]) / 5        # same assumption as the projection
    M_low  = (1 - spread) * M_avg
    M_high = (1 + spread) * M_avg

    totals(M) = begin
        sol = run_model(seed, β, μ, share, M, Float64(start_year), Float64(end_year))
        [sum(sol(Float64(y))) for y in years]
    end
    low, mid, high = totals(M_low), totals(M_avg), totals(M_high)

    # Census totals for the same years ([S2] / [S3] age–sex sums where available)
    census = [sum(filter(:year => ==(y), full).population) for y in years]
    err = 100 .* (mid .- census) ./ census

    fig = Figure(size = (1200, 740), figure_padding = (10, 70, 14, 10))
    xticks = collect(start_year:5:end_year)
    if last(xticks) != end_year
        push!(xticks, end_year)
    end
    ax = Axis(fig[1, 1], xlabel = "Year", ylabel = "Total population (millions)",
              title = "Hindcast from $(start_year): model vs Census",
              titlesize = 32, xlabelsize = 30, ylabelsize = 30,
              xticklabelsize = 26, yticklabelsize = 26,
              xticks = (xticks, string.(xticks)))
    band!(ax, years, low ./ 1e6, high ./ 1e6, color = (:steelblue, 0.3),
          label = "Model (migration ±$(round(Int, 100 * spread))%)")
    lines!(ax, years, mid ./ 1e6, color = :steelblue, linewidth = 2.5, label = "Model")
    scatter!(ax, years, census ./ 1e6, color = :black, markersize = 14, label = "Census estimate")
    # Dashed line exactly on 2020: start of contemporary model-input window
    # (pop series from 2020; migration 2021–25; fertility 2022–24; mortality 2022).
    data_start = 2020
    if data_start >= start_year && data_start <= end_year
        vlines!(ax, data_start; color = (:gray40, 0.95),
                linestyle = :dash, linewidth = 2.2)
        text!(ax, data_start + 0.25, maximum(high ./ 1e6) * 0.98;
              text = "model input data\n(from $(data_start))",
              align = (:left, :top), fontsize = 18, color = (:gray40, 0.95))
    end
    xlims!(ax, start_year, end_year)
    axislegend(ax, position = :lt, framevisible = false, labelsize = 24)
    mkpath(dirname(figfile))
    save(figfile, fig; px_per_unit = 2)
    pad_script = joinpath(@__DIR__, "..", "scripts", "pad_png_right.py")
    try
        run(`python3 $pad_script $figfile 180`)
    catch
    end

    println("Year   Model        Census       Error")
    for (y, m, c, e) in zip(years, mid, census, err)
        println("$y   $(round(Int, m))   $c   $(round(e, digits=2))%")
    end
    return (fig = fig, years = years, model = mid, census = census, err = err)
end
## save high mid low population runs
# low  = births × BIRTH_LOW_MULT (e.g. −20%), baseline migration
# mid  = baseline births / deaths / migration
# high = baseline births, migration × MIG_HIGH_MULT (e.g. +25%)
function save_totals(u0, β, μ, share, migration;
                     start_year = SEED_YEAR, end_year = END_YEAR,
                     birth_low = BIRTH_LOW_MULT, mig_high = MIG_HIGH_MULT,
                     file = "Data/Clean/model/pop/population_totals_$(start_year)_$(end_year).csv")

    years = start_year:end_year
    M_avg = sum(migration.net[end-4:end]) / 5

    totals(b, M) = begin
        sol = run_model(u0, b, μ, share, M, Float64(start_year), Float64(end_year))
        [sum(sol(Float64(y))) for y in years]
    end

    out = DataFrame(year = collect(years),
                    low  = round.(Int, totals(birth_low .* β, M_avg)),
                    mid  = round.(Int, totals(β, M_avg)),
                    high = round.(Int, totals(β, mig_high * M_avg)))

    mkpath(dirname(file))
    CSV.write(file, out)
    return out
end
