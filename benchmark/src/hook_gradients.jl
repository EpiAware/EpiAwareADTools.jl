# The value and gradient of the hooks, summed over 50 points, for each law a
# hook treats specially. The `AD gradients` group times the test scenarios,
# which do not cover every pair. The common delay laws have an entry per hook;
# each other law has one summing all six, to keep the suite short.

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
    common = ("LogNormal", "Gamma", "Weibull", "Normal", "Exponential")
    for (name, law, θ, xs) in laws
        calls = name in common ?
            [("$name $(nameof(hook))", (hook,)) for hook in hooks] :
            [("$name all hooks", hooks)]
        for (label, called) in calls
            f = _sum_of_hooks(law, called)
            group = BenchmarkGroup()
            SUITE["Hook gradients"][label] = group
            group["value"] = @benchmarkable $f($θ, $xs) seconds = 0.2
            for (backend_name, backend) in backends
                data = DI.Constant(xs)
                prep = try
                    DI.prepare_gradient(f, backend, θ, data)
                catch
                    continue
                end
                group[backend_name] = @benchmarkable DI.gradient(
                    $f, $prep, $backend, $θ, $data
                ) seconds = 0.2
            end
        end
    end
end
