# Every hook at both ends of the support, where a stock formula often gives
# `Inf` times zero.
@testsnippet SupportEdges begin
    using EpiAwareADTools, Distributions

    const LAWS = [
        ("Gamma(2)", θ -> Gamma(θ[1], θ[2]), [2.0, 1.0]),
        ("Gamma(.5)", θ -> Gamma(θ[1], θ[2]), [0.5, 1.0]),
        ("Exponential", θ -> Exponential(θ[1]), [1.3]),
        ("Weibull(.7)", θ -> Weibull(θ[1], θ[2]), [0.7, 3.0]),
        ("Weibull(1)", θ -> Weibull(θ[1], θ[2]), [1.0, 2.0]),
        ("Weibull(1.5)", θ -> Weibull(θ[1], θ[2]), [1.5, 3.0]),
        ("LogNormal", θ -> LogNormal(θ[1], θ[2]), [1.5, 0.75]),
        ("Frechet", θ -> Frechet(θ[1], θ[2]), [2.0, 3.0]),
        ("LogLogistic", θ -> LogLogistic(θ[1], θ[2]), [3.0, 2.0]),
        ("InverseGamma", θ -> InverseGamma(θ[1], θ[2]), [2.0, 1.0]),
        ("Chi", θ -> Chi(θ[1]), [3.0]),
        ("Chisq", θ -> Chisq(θ[1]), [3.0]),
        ("Erlang", θ -> Erlang(2, θ[1]), [1.5]),
        ("Beta", θ -> Beta(θ[1], θ[2]), [2.0, 3.0]),
        ("Beta(.5)", θ -> Beta(θ[1], θ[2]), [0.5, 0.5]),
        ("BetaPrime", θ -> BetaPrime(θ[1], θ[2]), [2.0, 3.0]),
        ("FDist", θ -> FDist(θ[1], θ[2]), [4.0, 6.0]),
        ("Uniform", θ -> Uniform(θ[1], θ[2]), [0.5, 2.0]),
        ("Pareto", θ -> Pareto(θ[1], θ[2]), [2.0, 1.0]),
        ("Rayleigh", θ -> Rayleigh(θ[1]), [1.5]),
        ("Normal", θ -> Normal(θ[1], θ[2]), [0.0, 1.0]),
        ("TDist", θ -> TDist(θ[1]), [4.0]),
        ("Gumbel", θ -> Gumbel(θ[1], θ[2]), [0.0, 1.0]),
        ("Laplace", θ -> Laplace(θ[1], θ[2]), [0.0, 1.0]),
        ("Logistic", θ -> Logistic(θ[1], θ[2]), [0.0, 1.0]),
        ("Cauchy", θ -> Cauchy(θ[1], θ[2]), [0.0, 1.0]),
        ("affine", θ -> θ[1] + Gamma(θ[2], 1.0), [1.0, 2.0]),
        (
            "truncated Gamma",
            θ -> truncated_ad_safe(
                Gamma(θ[1], θ[2]); lower = 1.0, upper = 5.0
            ),
            [2.0, 1.0],
        ),
        (
            "truncated Normal",
            θ -> truncated(Normal(θ[1], θ[2]); lower = 0.0, upper = 3.0),
            [0.5, 1.0],
        ),
        (
            "mixture",
            θ -> MixtureModel([Gamma(θ[1], 1.0), LogNormal(θ[2], 1.0)]),
            [2.0, 1.0],
        ),
        ("Poisson", θ -> Poisson(θ[1]), [3.0]),
        ("Binomial", θ -> Binomial(5, θ[1]), [0.3]),
        ("NegBin", θ -> NegativeBinomial(θ[1], θ[2]), [2.0, 0.4]),
    ]
    const HOOKS = (
        cdf_ad_safe => cdf, ccdf_ad_safe => ccdf, logcdf_ad_safe => logcdf,
        logccdf_ad_safe => logccdf, pdf_ad_safe => pdf,
        logpdf_ad_safe => logpdf,
    )
    ends(law, θ) = (minimum(law(θ)), maximum(law(θ)))
end

@testitem "hooks match Distributions at the ends of the support" tags = [
    :ad, :forwarddiff,
] setup = [SupportEdges] begin
    for (name, law, θ) in LAWS, (hook, stock) in HOOKS, x in ends(law, θ)
        want = stock(law(θ), x)
        # `Distributions` gives rounding noise for this one on a truncated law.
        hook === logccdf_ad_safe && x == maximum(law(θ)) && (want = -Inf)
        # Stock gives `NaN` or a wrong sign for a few of these.
        isnan(want) && continue
        @test hook(law(θ), x) ≈ want atol = 1.0e-12
    end
end

@testitem "hook gradients at the ends of the support" tags = [
    :ad, :forwarddiff, :reversediff_tape, :mooncake_reverse, :enzyme_reverse,
] setup = [SupportEdges] begin
    using ADTypes, ForwardDiff, ReverseDiff, Enzyme, Mooncake
    import DifferentiationInterface as DI

    backends = (
        AutoForwardDiff(), AutoReverseDiff(), AutoMooncake(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
    )
    for (name, law, θ) in LAWS, (hook, _) in HOOKS, x in ends(law, θ)
        f = p -> hook(law(p), x)
        g = q -> hook(law(q[1:(end - 1)]), q[end])
        density = hook === pdf_ad_safe || hook === logpdf_ad_safe
        for backend in backends
            constant = DI.gradient(f, backend, θ)
            moved = DI.gradient(g, backend, [θ; x])
            ok = !any(isnan, constant) && !any(isnan, moved[1:(end - 1)]) &&
                (density || !isnan(last(moved)))
            ok || @info "NaN" name hook x backend constant moved
            @test ok
        end
    end
end

@testitem "compiled ReverseDiff tapes replay the ends of the support" tags = [
    :ad, :reversediff_compiled,
] setup = [SupportEdges] begin
    using ForwardDiff, ReverseDiff

    for (name, law, θ) in LAWS, (hook, _) in HOOKS
        f = q -> hook(law(q[1:(end - 1)]), q[end])
        inside = [θ; quantile(law(θ), 0.4)]
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, inside))
        for x in ends(law, θ)
            q = [θ; x]
            result = ReverseDiff.DiffResults.GradientResult(q)
            ReverseDiff.gradient!(result, tape, q)
            value = ReverseDiff.DiffResults.value(result)
            got = ReverseDiff.DiffResults.gradient(result)
            ok = isequal(value, f(q)) || value ≈ f(q)
            ok &= !any(isnan, got[1:(end - 1)])
            ok || @info "replay" name hook x value f(q) got
            @test ok
        end
    end
end
