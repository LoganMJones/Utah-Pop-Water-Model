# p = (birth_rates, death_rates, migration_share, net_migrants)
function ode_sys_population!(du, u, p, t)
    birth_rates, death_rates, migration_share, net_migrants = p

    male_birth_fraction = 105 / 205 # ratio of males born (global average)

    # total instantaneous births (zero(eltype(u)) keeps ForwardDiff Duals intact)
    births = zero(eltype(u))
    for age in 15:49
        births += birth_rates[age + 1] * u[index("F", age)]
    end

    for sex in ("M", "F")
        for age in 0:85
            i = index(sex, age)

            # births and people aging up
            if age == 0
                if sex == "M"
                    inflow = births * male_birth_fraction
                else
                    inflow = births * (1 - male_birth_fraction)
                end
            else
                inflow = u[index(sex, age - 1)] # aging up
            end

            # outflows to next age group
            if age < 85
                outflow = u[i]
            else
                outflow = 0.0
            end

            # inflow - outflow - deaths + migrants into this cohort
            du[i] = inflow - outflow - death_rates[i] * u[i] + net_migrants * migration_share[i]
        end
    end
    return nothing
end

function run_model(u0, birth_rates, death_rates, migration_share, net_migrants, t0, t1)
    # Preserve eltype(u0) so ForwardDiff Duals flow through; Float64 path unchanged.
    T = eltype(u0)
    u0T = T.(u0)
    p = (birth_rates, death_rates, migration_share, net_migrants)
    prob = ODEProblem(ode_sys_population!, u0T, (Float64(t0), Float64(t1)), p)
    sol = solve(prob, Tsit5(); dtmax = 1.0, reltol = 1e-8, abstol = 1e-6)
    return sol
end


