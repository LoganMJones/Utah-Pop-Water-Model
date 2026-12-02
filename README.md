# Thirsty Utah: Population and Water Use

Utah cohort-component population ODE, residential + statewide M&I water use, and statewide \(W_{\mathrm{net}}\) accounting.

## Run

```julia
using Pkg
Pkg.activate(".")
Pkg.instantiate()
include("main.jl")                 # population + residential + sensitivity CSVs
run(`julia scripts/make_report_figs.jl`)  # regenerate Results/report/
```

Horizon knobs: [`src/config.jl`](src/config.jl).

## Layout

| Path | Role |
|------|------|
| `main.jl` | Population + residential projections |
| `scripts/make_report_figs.jl` | Rebuild report figures |
| `src/` | Model + plotting |
| `Data/Clean/` | Required inputs |
| `Data/Clean/forecast/` | Available supply + ag depletion inputs |
| `Results/report/` | Report figures |

## Report figures

### Baseline M&I

Utah Division of Water Resources data shows that about 69% of total M&I usage is depleted or consumed in Utah (calculated from UDWRe, 2025b).

![M&I use vs consumptive 1989-2024](Results/report/total_mi_use_vs_consumptive_1989_2024.png)

Utah Division of Water Resources shows that two thirds of residential water usage is potable water with the remaining one-third being secondary water.

![Residential use vs consumptive 2015-2022](Results/report/residential_use_vs_consumptive_2015_2022.png)

The primary driver of water use growth in Utah is expected to be due to our growing population.

![Statewide water accounting 2016-2024](Results/report/statewide_water_accounting_2016_2024.png)

### Population model

Our model forecasts that Utah's population will increase to between 4.40-4.88 million people by 2050.

![Population ribbon 2025-2050](Results/report/population_ribbon_2025_2050.png)

See below for population prediction comparison of our model against UofU's Gardner institute.

![Gardner comparison](Results/report/gardner_comparison.png)

Our population model baseline tracked Census values to within 0.75% and all Census estimates were contained by our high-low migration envelope for the period considered.

![Population hindcast](Results/report/population_backtest_ribbon.png)

To compare sensitivity between parameters we ran all scenarios at +-10% and found that our population model is most sensitive to births resulting in approximately a 3% magnitude shift in population by 2050.

![Population sensitivity](Results/report/population_sensitivity.png)

### Population-driven M&I

When we derive total M&I water depletions from our population model we get an envelope ranging from 636-1193 TAF per year by 2050.

![M&I depletion history and projection](Results/report/total_mi_depletion_history_and_projection.png)

![M&I depletion scenarios](Results/report/total_mi_depletion_scenarios.png)

Our seed of 0.3219 acre-feet, per person, per year was used to generate low, baseline, and high water conservation scenarios. The baseline scenario represented a 15.5% per capita usage decrease by 2050 from the 2025 seed, reflecting an interpolation of the States policy projection (UDWRe, 2019, p. ES-3).

![M&I conservation ribbon](Results/report/total_mi_conservation_ribbon_2025_2050.png)

Our model underestimated usage from 2016-2019 by about 10.6% on average, which was expected due to a historical decreasing trend in per-capita usage.

![M&I backtest depletions 2016-2024](Results/report/mi_backtest_depletion_2016_2024.png)

### Net water balance

Statewide leftover uses available supply minus M&I depletions, ag depletions, and the healthy-lake allotment. Coupled high demand / low supply stays negative through 2050.

![W_net statewide 2025-2050](Results/report/wnet_statewide_2025_2050.png)

I think our strongest takeaway at the state level is to highlight the necessary diversions to the GSL for returning to healthy levels.

![W_net stress test 2025-2050](Results/report/wnet_stress_test_2025_2050.png)

## Scenarios

- **Mid:** baseline fertility, mortality, average net migration
- **Low:** births -20%
- **High:** net migration +25%

## Acknowledgments

Thanks to **Reilly Williams** for the agricultural depletion model and forecast, and to **Aaron Jones** for the water-supply modeling and forecast.

## Sources

See [`SOURCES.md`](SOURCES.md).
