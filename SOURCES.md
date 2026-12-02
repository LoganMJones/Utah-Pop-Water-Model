# Data sources

| Tag | Used for |
|-----|----------|
| [S1] | Historical residential M&I / secondary AF (`Data/Clean/water/`) |
| [S2] | Statewide population totals / hindcast Census benchmarks |
| [S3] | Age–sex seed population (`Data/Clean/population.csv`) |
| [S4] | Fertility / birth rates (`Data/Clean/fertility.csv`) |
| [S5] | Survival / mortality (`Data/Clean/survival.csv`) |
| [S6] | Net migration levels (`Data/Clean/migration.csv`) |
| [S7] | State conservation goal path (`PC_GOAL_END` = 0.845) |
| [S8] | Gardner low / baseline / high (`gardner_population_2030_2050.csv`) |
| [S9] | Domestic (indoor) depletion fraction for residential potable |
| [S10] | Outdoor / secondary residential depletion fraction |
| [S11] | Statewide M&I diversions / depletions, water years 1989–2024 |
| [S12] | Great Salt Lake healthy-elevation inflow allotment (\(U_{\mathrm{GSL}}\)) |

---

**[S1]** Utah Division of Water Resources. *Municipal and Industrial Water Use Data*, calendar years 2015–2022. https://dwre-utahdnr.opendata.arcgis.com/pages/municipal-and-industrial-data

**[S2]** U.S. Census Bureau, Population Division. Annual state population estimates: intercensal 2010–2019 and Vintage 2025 (2020–2025).

**[S3]** U.S. Census Bureau, Population Division. *Annual Estimates of the Resident Population by Single Year of Age and Sex for Utah: April 1, 2020 to July 1, 2025* (SC-EST2025-SYASEX-49).  
https://www.census.gov/data/tables/time-series/demo/popest/2020s-state-detail.html

**[S4]** CDC WONDER Natality, 2016–2024 (model uses 2022–2024 rates).  
https://wonder.cdc.gov/natality-expanded-current.html

**[S5]** NCHS. *U.S. State Life Tables, 2022*. NVSR Vol. 74, No. 12, 2025.  
https://ftp.cdc.gov/pub/Health_Statistics/NCHS/Publications/NVSR/74-12/

**[S6]** U.S. Census Bureau. Vintage 2025 components of change (NST-EST2025-ALLDATA).  
https://www.census.gov/data/tables/time-series/demo/popest/2020s-national-total.html

**[S7]** Utah Division of Water Resources. (2019). *Utah’s regional M&I water conservation goals*.  
https://water.utah.gov/wp-content/uploads/2019/12/Regional-Water-Conservation-Goals-Report-Final.pdf

**[S8]** Kem C. Gardner Policy Institute. *Utah 2065: Long-Term Planning Projection (Vintage 2025)*.  
https://gardner.utah.edu/utah-demographics/population-projections/utah-2065-long-term-vintage-2025/

**[S9]** Utah Division of Water Rights diversion / depletion calculator — domestic depletion default **20%**.  
https://waterrights.utah.gov/automm/calculator.asp

**[S10]** Utah Division of Water Resources. *Utah Water Budget* handout (Dec 2025) — **91%** outdoor depletion.  
https://water.utah.gov/wp-content/uploads/2025/12/Utah-Water-Budget-Handout.pdf

**[S11]** Utah Division of Water Resources. (2025). *Utah water budget data, water years 1989–2024*.  
https://dwre-utahdnr.opendata.arcgis.com/pages/water-budget-data

**[S12]** Great Salt Lake Strike Team. (2025). *Great Salt Lake data and insights summary* — ~770–800 KAF/yr recovery-scale inflow; this project uses \(U_{\mathrm{GSL}}=800{,}000\) AFY.  
https://d36oiwf74r1rap.cloudfront.net/wp-content/uploads/2025/01/GSL-Jan2025.pdf

**Team forecast inputs.** Available supply (`Data/Clean/forecast/water_supply_available_2026_2050.csv`) from Aaron Jones. Agricultural depletion constants / series (`Data/Clean/forecast/agriculture_depletions.csv`) from Reilly Williams.
