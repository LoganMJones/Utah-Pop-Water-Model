# Projection horizon and scenario knobs (read by main.jl / helpers / scripts).

const SEED_YEAR = 2025
const END_YEAR = 2050
const MIG_START_YEAR = 2021
const MIG_END_YEAR = 2025
const MIG_SPREAD = 0.25
const BIRTH_LOW_MULT = 0.80
const MIG_HIGH_MULT = 1.0 + MIG_SPREAD
const HINDCAST_START_YEAR = 2010

# Per-capita paths by end of horizon (multipliers on calibrated AF/person).
# [S7] remaining gap to 2019-report 2050 path ≈ 0.845.
const PC_GOAL_END = 0.845
const PC_LOW_END = 0.65
const PC_HIGH_END = 1.10

const HIST_WATER_START = 2015
const HIST_WATER_END = 2022
const SEC_REPORTED_END = 2017

const RESULTS_REPORT = joinpath("Results", "report")
