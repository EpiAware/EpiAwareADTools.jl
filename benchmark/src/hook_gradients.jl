# The value and gradient of all six hooks, summed over 50 points, for each law
# a hook treats specially. The `AD gradients` group times the test scenarios,
# which do not cover every law. One entry a law keeps the suite short, as each
# entry compiles its gradients afresh.

using ADTypes: AutoEnzyme, AutoForwardDiff, AutoMooncake
import DifferentiationInterface as DI
using Enzyme: Enzyme
using ForwardDiff: ForwardDiff
using Mooncake: Mooncake

SUITE["Hook gradients"] = BenchmarkGroup()

function _sum_of_hooks(law::L, hooks::H) where {L, H <: Tuple}
    return (p, v) -> (d = law(p); sum(u -> sum(h -> h(d, u), hooks), v))
end

let positive = collect(range(0.5, 20.0; length = 50)),
        unit = collect(range(0.05, 0.95; length = 50)),
        counts = collect(0.0:1.0:49.0)

    laws = (
        ("LogNormal", p -> LogNormal(p[1], p[2]), [1.5, 0.5], positive),
        ("Gamma", p -> Gamma(p[1], p[2]), [2.0, 2.6], positive),
        ("Weibull", p -> Weibull(p[1], p[2]), [1.5, 4.0], positive),
        ("Normal", p -> Normal(p[1], p[2]), [1.0, 2.0], positive),
        ("Exponential", p -> Exponential(p[1]), [2.0], positive),
        ("InverseGamma", p -> InverseGamma(p[1], p[2]), [3.0, 2.0], positive),
        ("Beta", p -> Beta(p[1], p[2]), [2.0, 3.0], unit),
        ("Erlang", p -> Erlang(3, p[1]), [1.5], positive),
        ("Chi", p -> Chi(p[1]), [3.0], positive),
        ("Chisq", p -> Chisq(p[1]), [3.0], positive),
        ("BetaPrime", p -> BetaPrime(p[1], p[2]), [2.0, 3.0], positive),
        ("FDist", p -> FDist(p[1], p[2]), [4.0, 6.0], positive),
        ("TDist", p -> TDist(p[1]), [4.0], positive),
        ("Skellam", p -> Skellam(p[1], p[2]), [3.0, 2.0], counts),
        ("Poisson", p -> Poisson(p[1]), [3.0], counts),
        ("Binomial", p -> Binomial(60, p[1]), [0.3], counts),
        ("LogLogistic", p -> LogLogistic(p[1], p[2]), [3.0, 2.0], positive),
        ("Uniform", p -> Uniform(p[1], p[2]), [0.1, 25.0], positive),
        ("affine", p -> p[1] + Gamma(p[2], 1.0), [0.1, 2.0], positive),
        (
            "mixture",
            p -> MixtureModel([Gamma(p[1], 1.0), Gamma(p[2], 2.0)]),
            [2.0, 3.0], positive,
        ),
        (
            "truncated LogNormal",
            p -> truncated(LogNormal(p[1], p[2]); upper = 30.0),
            [1.5, 0.5], positive,
        ),
        (
            "censored Gamma",
            p -> censored(Gamma(p[1], p[2]); upper = 15.0),
            [2.0, 2.6], positive,
        ),
    )
    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        pdf_ad_safe, logpdf_ad_safe,
    )
    backends = (
        "Enzyme reverse" => AutoEnzyme(;
            mode = Enzyme.Reverse, function_annotation = Enzyme.Const
        ),
        "Mooncake reverse" => AutoMooncake(; config = nothing),
        "ForwardDiff" => AutoForwardDiff(),
    )
    for (name, law, θ, xs) in laws
        f = _sum_of_hooks(law, hooks)
        group = BenchmarkGroup()
        SUITE["Hook gradients"][name] = group
        group["value"] = @benchmarkable $f($θ, $xs) seconds = 0.2
        for (backend_name, backend) in backends
            data = DI.Constant(xs)
            prep = try
                DI.prepare_gradient(f, backend, θ, data)
            catch err
                @warn "Skipping $backend_name for $name" exception = err
                continue
            end
            group[backend_name] = @benchmarkable DI.gradient(
                $f, $prep, $backend, $θ, $data
            ) seconds = 0.2
        end
    end
end

SUITE["Delay model"] = BenchmarkGroup()

# Daily counts of a right-truncated delay, scored as a model would. It is timed
# whole, as a cost in how the hooks are called need not show in them one at a
# time. Allocations are recorded too, and should not grow with the rows.
function _delay_loglik(p, rows)
    lp = zero(eltype(p))
    for (y, D, x) in rows
        d = truncated_ad_safe(LogNormal(p[1] + p[2] * x, p[3]); upper = D)
        lp += log(cdf_ad_safe(d, y + 1) - cdf_ad_safe(d, y))
    end
    return lp
end

let θ = [1.3, -0.4, 0.55],
        rows = [
        (Float64(i % 7), Float64(8 + i % 40), Float64(i % 2))
            for i in 1:1000
    ]

    group = SUITE["Delay model"]["right truncated LogNormal"] = BenchmarkGroup()
    group["value"] = @benchmarkable _delay_loglik($θ, $rows) seconds = 1
    for (name, backend) in (
            "Enzyme reverse" => AutoEnzyme(;
                mode = Enzyme.Reverse, function_annotation = Enzyme.Const
            ),
            "Mooncake reverse" => AutoMooncake(; config = nothing),
        )
        data = DI.Constant(rows)
        prep = DI.prepare_gradient(_delay_loglik, backend, θ, data)
        group[name] = @benchmarkable DI.gradient(
            _delay_loglik, $prep, $backend, $θ, $data
        ) seconds = 1
    end
end

SUITE["Densities"] = BenchmarkGroup()

# The calls a numeric convolution makes, one at a time and summed over the
# counts, where a cost in how a backend traces a hook shows.
function _count_plus_delay(p, x)
    return sum(0:8) do k
        pdf_ad_safe(Poisson(p[1]), k) * pdf_ad_safe(Gamma(p[2], p[3]), x - k)
    end
end

let backends = (
        "Enzyme reverse" => AutoEnzyme(;
            mode = Enzyme.Reverse, function_annotation = Enzyme.Const
        ),
        "Mooncake reverse" => AutoMooncake(; config = nothing),
        "ForwardDiff" => AutoForwardDiff(),
    ),
        cases = (
        ("Gamma pdf", (p, x) -> pdf_ad_safe(Gamma(p[1], p[2]), x), [2.0, 1.5]),
        (
            "LogNormal pdf",
            (p, x) -> pdf_ad_safe(LogNormal(p[1], p[2]), x), [1.0, 0.5],
        ),
        (
            "Gamma ccdf",
            (p, x) -> ccdf_ad_safe(Gamma(p[1], p[2]), x), [2.0, 1.5],
        ),
        ("count plus delay", _count_plus_delay, [3.0, 2.0, 1.5]),
    )

    for (name, f, θ) in cases
        group = SUITE["Densities"][name] = BenchmarkGroup()
        data = DI.Constant(5.3)
        group["value"] = @benchmarkable $f($θ, 5.3)
        for (backend_name, backend) in backends
            prep = DI.prepare_gradient(f, backend, θ, data)
            group[backend_name] = @benchmarkable DI.gradient(
                $f, $prep, $backend, $θ, $data
            )
        end
    end
end
