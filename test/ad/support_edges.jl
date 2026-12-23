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

@testsnippet OutsideSupport begin
    using EpiAwareADTools, Distributions

    # The families whose stock formulas are not flat off the support. Each law
    # and hook compiles afresh on each backend, so the list is kept short.
    const OUTSIDE_LAWS = [
        ("Exponential", θ -> Exponential(θ[1]), [1.3]),
        ("Uniform", θ -> Uniform(θ[1], θ[2]), [0.5, 2.0]),
        ("Frechet", θ -> Frechet(θ[1], θ[2]), [2.0, 3.0]),
        ("LogLogistic", θ -> LogLogistic(θ[1], θ[2]), [3.0, 2.0]),
        ("LogUniform", θ -> LogUniform(θ[1], θ[2]), [1.0, 3.0]),
        ("Triangular", θ -> TriangularDist(θ[1], θ[2]), [1.0, 3.0]),
        ("Geometric", θ -> Geometric(θ[1]), [0.3]),
        ("affine", θ -> θ[1] + Gamma(θ[2], 1.0), [1.0, 2.0]),
    ]

    # Points strictly off the support, and for a count also between its
    # points, where only the density is off it.
    function outside(d, hook)
        x = Float64[minimum(d) - 0.7, maximum(d) + 0.7]
        filter!(isfinite, x)
        density = hook === pdf_ad_safe || hook === logpdf_ad_safe
        density && d isa DiscreteUnivariateDistribution && push!(x, 1.5)
        return x
    end
end

@testitem "hooks are flat off the support" tags = [
    :ad, :forwarddiff, :reversediff_tape, :mooncake_reverse, :enzyme_reverse,
    :mooncake_forward, :enzyme_forward,
] setup = [SupportEdges, OutsideSupport] begin
    using ADTypes, ForwardDiff, ReverseDiff, Enzyme, Mooncake
    import DifferentiationInterface as DI

    backends = (
        AutoForwardDiff(), AutoReverseDiff(),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoEnzyme(; mode = Enzyme.Forward, function_annotation = Enzyme.Const),
    )
    for (name, law, θ) in OUTSIDE_LAWS, (hook, stock) in HOOKS
        for x in outside(law(θ), hook)
            # Stock gives `NaN` or throws for a few of these.
            want = try
                stock(law(θ), x)
            catch
                NaN
            end
            got = hook(law(θ), x)
            @test !isnan(got)
            isnan(want) || @test got ≈ want atol = 1.0e-12
            f = p -> hook(law(p), x)
            for backend in backends
                got = DI.gradient(f, backend, θ)
                ok = all(iszero, got)
                ok || @info "not flat" name hook x backend got
                @test ok
            end
        end
    end
end

@testitem "gamma hooks at a scale that has underflowed" tags = [
    :ad, :forwarddiff, :reversediff_tape,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        pdf_ad_safe, logpdf_ad_safe,
    )
    # `exp(u)` is zero, subnormal and tiny. No value is `NaN`, and no step
    # throws, so that a sampler can reject it.
    for hook in hooks, u in (-3000.0, -720.0, -46.0), k in (0.5, 2.0),
            x in (3.0, 1.0e300)

        f = v -> hook(Gamma(k, exp(v[1]); check_args = false), x)
        @test !isnan(f([u]))
        @test !any(isnan, ForwardDiff.gradient(f, [u]))
        @test !any(isnan, ReverseDiff.gradient(f, [u]))
    end

    # In the far tail `∂ log Q / ∂ log θ` tends to `x / θ`.
    for k in (0.5, 2.0, 7.0), θ in (1.0e-20, 1.0e-6)
        d = ForwardDiff.derivative(s -> logccdf_ad_safe(Gamma(k, s), 3.0), θ)
        @test d * θ^2 / 3.0 ≈ 1 rtol = 1.0e-5
    end
end

@testitem "gamma survival far into the right tail" tags = [:ad] begin
    using EpiAwareADTools, Distributions

    @test ccdf_ad_safe(Gamma(2.0, 1.0), 60.0) ≈ 5.341471565244884e-25
    @test ccdf_ad_safe(Gamma(1.0, 1.0), 200.0) ≈ exp(-200)
end

# A count that subtypes nothing in `Distributions`.
@testsnippet DuckCount begin
    using EpiAwareADTools, Distributions

    struct DuckPoisson{T}
        d::Poisson{T}
    end
    Distributions.cdf(x::DuckPoisson, v::Real) = cdf(x.d, v)
    Distributions.ccdf(x::DuckPoisson, v::Real) = ccdf(x.d, v)
    Distributions.logcdf(x::DuckPoisson, v::Real) = logcdf(x.d, v)
    Distributions.logccdf(x::DuckPoisson, v::Real) = logccdf(x.d, v)
    Base.minimum(::DuckPoisson) = 0
    Base.maximum(::DuckPoisson) = Inf
end

@testitem "hooks keep the mass at the lower edge" tags = [
    :ad, :forwarddiff,
] setup = [DuckCount] begin
    hooks = (
        cdf_ad_safe => cdf, ccdf_ad_safe => ccdf, logcdf_ad_safe => logcdf,
        logccdf_ad_safe => logccdf,
    )
    laws = (
        DuckPoisson(Poisson(3.0)),
        censored(Normal(0.0, 1.0); lower = 0.0),
        censored(Gamma(2.0, 1.0); lower = 1.0, upper = 4.0),
        truncated(censored(Normal(0.0, 1.0); lower = 0.0); upper = 2.0),
        1.0 + 2.0 * censored(Normal(0.0, 1.0); lower = 0.0),
        MixtureModel([censored(Normal(0.0, 1.0); lower = 0.0), Normal()]),
        Poisson(3.0),
    )
    for d in laws, (hook, stock) in hooks
        x = minimum(d)
        isfinite(x) || continue
        @test hook(d, x) ≈ stock(d, x)
    end
end
