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

@testitem "survival either side of the change of route" tags = [:ad] begin
    using EpiAwareADTools, Distributions, ForwardDiff

    # The Gamma survival changes route at `x = θ (k + 4√k + 8)`.
    for k in (0.1, 2.0, 50.0), side in (0.999999, 1.000001)
        p = [k, 1.7, side * 1.7 * (k + 4 * sqrt(k) + 8)]
        hook(q) = ccdf_ad_safe(Gamma(q[1], q[2]), q[3])
        ref(q) = exp(logccdf_ad_safe(Gamma(q[1], q[2]), q[3]))
        @test hook(p) ≈ ref(p) rtol = 1.0e-6
        @test ForwardDiff.gradient(hook, p) ≈
            ForwardDiff.gradient(ref, p) rtol = 1.0e-4
    end

    # A truncated law changes route at a survival of 1e-6.
    top = 30.0
    for q in (2.0e-6, 5.0e-7)
        law = LogNormal(1.0, 0.5)
        x = quantile(law, (1 - q) * cdf(law, top))
        hook(p) = ccdf_ad_safe(
            truncated_ad_safe(LogNormal(p[1], p[2]); upper = top), x
        )
        ref(p) = (
            cdf(LogNormal(p[1], p[2]), top) -
                cdf(LogNormal(p[1], p[2]), x)
        ) / cdf(LogNormal(p[1], p[2]), top)
        p = big.([1.0, 0.5])
        @test hook([1.0, 0.5]) ≈ ref(p) rtol = 1.0e-6
        @test ForwardDiff.gradient(hook, [1.0, 0.5]) ≈
            ForwardDiff.gradient(ref, p) rtol = 1.0e-4
    end
end

@testitem "a law of a user's own with mass at infinity" tags = [:ad] begin
    using EpiAwareADTools, Distributions, ForwardDiff

    # An event that happens with probability `p`, and otherwise never.
    struct Thinned{T, D <: UnivariateDistribution} <:
        ContinuousUnivariateDistribution
        p::T
        inner::D
    end
    Distributions.cdf(d::Thinned, v::Real) = d.p * cdf(d.inner, v)
    Distributions.ccdf(d::Thinned, v::Real) = 1 - cdf(d, v)
    Distributions.logcdf(d::Thinned, v::Real) = log(cdf(d, v))
    Distributions.logccdf(d::Thinned, v::Real) = log(ccdf(d, v))
    Distributions.pdf(d::Thinned, v::Real) = d.p * pdf(d.inner, v)
    Distributions.logpdf(d::Thinned, v::Real) = log(pdf(d, v))
    Base.minimum(d::Thinned) = minimum(d.inner)
    Base.maximum(d::Thinned) = maximum(d.inner)

    unbounded = Thinned(0.2, Gamma(3.0, 2.0))
    bounded = Thinned(0.2, Uniform(0.0, 5.0))
    hooks = (
        cdf_ad_safe => cdf, ccdf_ad_safe => ccdf,
        logcdf_ad_safe => logcdf, logccdf_ad_safe => logccdf,
    )
    laws = [
        unbounded, bounded,
        truncated(unbounded; lower = 1.0), truncated(bounded; upper = 4.0),
        censored(unbounded; lower = 1.0), censored(bounded; upper = 4.0),
        2.0 * unbounded + 1.5, 2.0 * bounded + 1.5,
    ]
    for d in laws, x in (min(maximum(d), 100.0), Inf), (hook, stock) in hooks

        @test hook(d, x) ≈ stock(d, x)
    end
    @test logccdf_ad_safe(unbounded, Inf) ≈ log(0.8)
    @test cdf_ad_safe(bounded, 5.0) ≈ 0.2
    @test cdf_ad_safe(Gamma(3.0, 2.0), Inf) == 1
    @test ccdf_ad_safe(Uniform(0.0, 5.0), 5.0) == 0

    # An upper bound at the top of the support still leaves mass beyond it.
    for (d, upper) in ((unbounded, Inf), (bounded, 5.0))
        t = truncated_ad_safe(d, nothing, upper)
        @test cdf(t, 2.0) ≈ cdf(truncated(d; upper), 2.0)
    end

    for x in (5.0, Inf)
        g = ForwardDiff.derivative(
            p -> logccdf_ad_safe(Thinned(p, Uniform(0.0, 5.0)), x), 0.2
        )
        @test g ≈ -1.25
    end
end

@testitem "a NaN point or parameter stays NaN" tags = [:ad, :forwarddiff] begin
    using EpiAwareADTools, Distributions, ForwardDiff

    nocheck(D) = p -> D(p...; check_args = false)
    laws = (
        (nocheck(Gamma), [2.0, 1.5]), (nocheck(LogNormal), [1.0, 0.5]),
        (nocheck(Weibull), [2.0, 1.5]), (nocheck(Exponential), [1.5]),
        (nocheck(InverseGamma), [2.0, 1.5]), (nocheck(Chi), [3.0]),
        (nocheck(Chisq), [3.0]), (nocheck(BetaPrime), [2.0, 3.0]),
        (nocheck(FDist), [4.0, 6.0]), (nocheck(Beta), [2.0, 3.0]),
        (nocheck(Normal), [1.0, 2.0]), (nocheck(TDist), [4.0]),
        (p -> Erlang(2, p[1]; check_args = false), [1.5]),
        (
            p -> truncated(
                LogNormal(p[1], p[2]; check_args = false); upper = 5.0
            ), [1.0, 0.5],
        ),
    )
    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        pdf_ad_safe, logpdf_ad_safe,
    )
    # A `NaN` parameter may be refused when the gradient is taken.
    gradient(f, θ) =
    try
        ForwardDiff.gradient(f, θ)
    catch e
        e isa DomainError || rethrow()
        nothing
    end

    for (law, θ) in laws, hook in hooks
        at_nan(q) = hook(law(q), NaN)
        @test isnan(at_nan(θ))
        @test all(isnan, ForwardDiff.gradient(at_nan, θ))
        for i in eachindex(θ)
            q = copy(θ)
            q[i] = NaN
            at_point(r) = hook(law(r), 0.7)
            @test isnan(at_point(q))
            g = gradient(at_point, q)
            @test g === nothing || all(isnan, g)
        end
    end
end

# Laws with mass, or none, at an edge of the support, and types of a user's own.
@testsnippet EdgeLaws begin
    using EpiAwareADTools, Distributions

    # A count that subtypes nothing in `Distributions`.
    struct DuckCount{T}
        d::Poisson{T}
        low::Int
    end
    # A continuous law with mass at both ends.
    struct DuckBounded end
    # A continuous law over the whole line.
    struct DuckLine
        d::Normal{Float64}
    end
    for f in (:cdf, :ccdf, :logcdf, :logccdf, :pdf, :logpdf)
        @eval Distributions.$f(x::DuckCount, v::Real) = $f(x.d + x.low, v)
        @eval Distributions.$f(x::DuckLine, v::Real) = $f(x.d, v)
        @eval function Distributions.$f(::DuckBounded, v::Real)
            inner = censored(Uniform(); lower = 0.25, upper = 0.75)
            return $f(inner, v < 0.5 ? v + 0.25 : v - 0.25)
        end
    end
    # A discrete law of a user's own, on the half integers.
    struct DuckHalves <: DiscreteUnivariateDistribution end
    Distributions.pdf(::DuckHalves, v::Real) = v in (0.5, 1.5) ? 0.5 : 0.0
    Distributions.logpdf(d::DuckHalves, v::Real) = log(pdf(d, v))
    Base.minimum(::DuckHalves) = 0.5
    Base.maximum(::DuckHalves) = 1.5
    Base.minimum(d::DuckCount) = d.low
    Base.maximum(::DuckCount) = Inf
    Base.minimum(::DuckLine) = -Inf
    Base.maximum(::DuckLine) = Inf
    Base.minimum(::DuckBounded) = 0.0
    Base.maximum(::DuckBounded) = 1.0

    const N = Normal(0.3, 1.2)
    const G = Gamma(2.0, 1.0)
    const EDGE_LAWS = [
        censored(N; lower = 0.0), censored(N; upper = 1.0),
        censored(N; lower = 0.0, upper = 1.0),
        censored(G; lower = 1.0), censored(G; upper = 3.0),
        censored(G; lower = 1.0, upper = 3.0),
        censored(Poisson(3.0); lower = 1, upper = 5),
        censored(Poisson(3.0); lower = 1.5, upper = 4.5),
        censored(Uniform(); lower = 0.0, upper = 1.0),
        censored(LogNormal(); lower = 0.5, upper = 2.0),
        MixtureModel([Dirac(0), Poisson(3.0)], [0.3, 0.7]),
        MixtureModel([Dirac(5), Binomial(5, 0.3)], [0.3, 0.7]),
        MixtureModel(
            [censored(N; lower = 0.0), censored(G; lower = 0.0)], [0.4, 0.6]
        ),
        1.5 + Poisson(3.0), -2.0 * Poisson(3.0), -2 * Binomial(5, 0.3) + 4,
        truncated(1.5 + Poisson(3.0); upper = 6.0),
        truncated(Poisson(3.0); lower = 1, upper = 5),
        truncated(Poisson(3.0); lower = 2),
        truncated(censored(N; lower = 0.0); upper = 2.0),
        truncated(censored(N; lower = 0.0, upper = 2.0); lower = -1.0),
        truncated(censored(N; lower = 0.0); lower = 0.0, upper = 2.0),
        censored(truncated(N; lower = 0.0, upper = 3.0); lower = 1.0),
        1.0 + 2.0 * censored(N; lower = 0.0),
        -2.0 * censored(N; lower = 0.0) + 1.0,
        -1.0 * censored(G; lower = 1.0, upper = 3.0),
        OrderStatistic(Poisson(3.0), 3, 2), Binomial(4, 0.4), Dirac(1.0),
        DiscreteNonParametric([1.0, 2.5], [0.4, 0.6]),
        Categorical([0.2, 0.8]), DiscreteUniform(2, 4), Geometric(0.3),
        DuckCount(Poisson(3.0), 0), DuckCount(Poisson(3.0), 2),
        DuckLine(N), DuckBounded(),
    ]
    const CDFS = (
        cdf_ad_safe => cdf, ccdf_ad_safe => ccdf, logcdf_ad_safe => logcdf,
        logccdf_ad_safe => logccdf,
    )
    const DENSITIES = (pdf_ad_safe => pdf, logpdf_ad_safe => logpdf)

    # `Distributions` is wrong in three places. A truncated count loses its
    # lowest point from `ccdf`, rounding leaves a tail above the top of some
    # laws, and a negated censored law has its mass on the wrong side.
    function truth(stock, d, x)
        if d isa Distributions.ContinuousAffineDistribution &&
                d.ρ isa Distributions.Censored && d.σ < 0 &&
                stock !== pdf && stock !== logpdf
            top = x == maximum(d)
            # `P(Y <= x)`: all of it at the top, the mass at the bottom.
            p = top ? 1.0 : pdf(d.ρ, (x - d.μ) / d.σ)
            stock === cdf && return p
            stock === ccdf && return 1 - p
            stock === logcdf && return log(p)
            return log1p(-p)
        end
        if d isa Truncated{<:DiscreteUnivariateDistribution} &&
                x == minimum(d)
            stock === ccdf && return 1 - pdf(d, x)
            stock === logccdf && return log1p(-pdf(d, x))
        end
        x == maximum(d) && stock === logccdf && return -Inf
        return stock(d, x)
    end
end

@testitem "hooks keep the mass at each end of the support" tags = [
    :ad, :forwarddiff,
] setup = [EdgeLaws] begin
    for d in EDGE_LAWS, (hook, stock) in (CDFS..., DENSITIES...)
        for x in (minimum(d), maximum(d))
            isfinite(x) || continue
            want = truth(stock, d, x)
            isnan(want) && continue
            got = hook(d, x)
            ok = got == want || isapprox(got, want; atol = 1.0e-12)
            ok || @info "edge" d hook x got want
            @test ok
        end
    end
    # No closed form under a negative scale for a law with a censored part.
    d = -1.0 * truncated(censored(N; lower = 0.0); upper = 2.0)
    @test_throws ArgumentError cdf_ad_safe(d, -1.0)

    # A count shifted off the integers has its density at its own points.
    for d in (1.5 + Poisson(3.0), truncated(1.5 + Poisson(3.0); upper = 6.0))
        @test pdf_ad_safe(d, 3.5) == pdf(d, 3.5) > 0
        @test logpdf_ad_safe(d, 3.5) == logpdf(d, 3.5)
        @test pdf_ad_safe(d, 3.0) == 0
    end
    for x in (0.5, 1.0, 1.5)
        @test pdf_ad_safe(DuckHalves(), x) == pdf(DuckHalves(), x)
        @test logpdf_ad_safe(DuckHalves(), x) == logpdf(DuckHalves(), x)
    end
end

@testitem "censored hooks differentiate" tags = [
    :ad, :forwarddiff, :reversediff_tape, :reversediff_compiled,
    :mooncake_reverse, :mooncake_forward, :enzyme_reverse, :enzyme_forward,
] setup = [EdgeLaws] begin
    using ADTypes, ForwardDiff, ReverseDiff, Enzyme, Mooncake
    import DifferentiationInterface as DI

    backends = (
        AutoForwardDiff(), AutoReverseDiff(),
        AutoReverseDiff(; compile = true),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoEnzyme(; mode = Enzyme.Forward, function_annotation = Enzyme.Const),
    )
    law(θ) = censored(Gamma(θ[1], θ[2]); lower = 1.0, upper = 4.0)
    θ = [2.0, 1.0]
    for (hook, stock) in (CDFS..., DENSITIES...), x in (1.0, 2.0, 4.0)
        # Stock has no derivative in the shape, so take differences.
        want = map(1:2) do i
            # A constant, such as `logccdf` from the upper bound, is flat.
            isfinite(stock(law(θ), x)) || return 0.0
            h = 1.0e-6 .* (1:2 .== i)
            (stock(law(θ .+ h), x) - stock(law(θ .- h), x)) / 2.0e-6
        end
        @test hook(law(θ), x) ≈ stock(law(θ), x)
        for backend in backends
            got = DI.gradient(p -> hook(law(p), x), backend, θ)
            @test got ≈ want rtol = 1.0e-5 atol = 1.0e-7
        end
    end
end

@testitem "gradients far past a sharp Weibull law are finite" tags = [:ad] begin
    using EpiAwareADTools, Distributions
    using ADTypes, ForwardDiff, ReverseDiff, Enzyme, Mooncake
    import DifferentiationInterface as DI

    backends = (
        AutoForwardDiff(), AutoReverseDiff(), AutoReverseDiff(compile = true),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.set_runtime_activity(Enzyme.Reverse)),
        AutoEnzyme(; mode = Enzyme.set_runtime_activity(Enzyme.Forward)),
    )
    p = [1.0e6, 5.0]
    for hook in (cdf_ad_safe, logcdf_ad_safe, ccdf_ad_safe, pdf_ad_safe)
        f = q -> hook(Weibull(q[1], q[2]), 5.005)
        for backend in backends
            @test DI.gradient(f, backend, p) == [0.0, 0.0]
        end
    end
    # The log survival and log density fall without limit, and are held at a
    # large finite value, with a finite gradient.
    for hook in (logccdf_ad_safe, logpdf_ad_safe)
        f = q -> hook(Weibull(q[1], q[2]), 5.005)
        for backend in backends
            @test isfinite(f(p))
            @test all(isfinite, DI.gradient(f, backend, p))
        end
    end
    # Elsewhere the values are those of `Distributions`, taken in `BigFloat`
    # as `(t / θ)^α` underflows in `Float64` at the first time.
    d = Weibull(1.7, 2.3)
    exact = Weibull(big(1.7), big(2.3))
    for (hook, stock) in (
            (cdf_ad_safe, cdf), (logcdf_ad_safe, logcdf),
            (ccdf_ad_safe, ccdf), (logccdf_ad_safe, logccdf),
            (pdf_ad_safe, pdf), (logpdf_ad_safe, logpdf),
        )
        for t in (1.0e-200, 0.4, 2.3, 9.0)
            @test hook(d, t) ≈ Float64(stock(exact, big(t))) rtol = 1.0e-14
        end
    end
end

@testitem "Weibull and LogLogistic hooks far into their tails" tags = [
    :ad, :forwarddiff, :reversediff_tape, :mooncake_reverse, :enzyme_reverse,
    :mooncake_forward, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions
    using ADTypes, ForwardDiff, ReverseDiff, Enzyme, Mooncake
    import DifferentiationInterface as DI

    backends = (
        AutoForwardDiff(), AutoReverseDiff(), AutoReverseDiff(compile = true),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoEnzyme(; mode = Enzyme.Forward, function_annotation = Enzyme.Const),
    )
    weibull(p) = Weibull(p[1], p[2]; check_args = false)
    loglogistic(p) = LogLogistic(p[1], p[2]; check_args = false)

    # `(x / θ)^α` underflows, so the log CDF is `α log(x / θ)`.
    for x in (1.0e-30, 1.0e-3), backend in backends
        f = p -> logcdf_ad_safe(weibull(p), x)
        @test f([100.0, 9.9]) ≈ 100 * log(x / 9.9)
        @test DI.gradient(f, backend, [100.0, 9.9]) ≈
            [log(x / 9.9), -100 / 9.9]
    end

    # The CDF and density are flat where they round to zero or one.
    cases = [
        (cdf_ad_safe, 1.0e-9, 0.0), (cdf_ad_safe, 1.0e30, 1.0),
        (ccdf_ad_safe, 1.0e-30, 1.0), (ccdf_ad_safe, 1.0e30, 0.0),
        (pdf_ad_safe, 1.0e-9, 0.0), (pdf_ad_safe, 1.0e30, 0.0),
    ]
    for (hook, x, want) in cases, backend in backends
        f = p -> hook(loglogistic(p), x)
        @test f([5.0, 38.0]) ≈ want atol = 1.0e-200
        @test all(g -> abs(g) < 1.0e-200, DI.gradient(f, backend, [5.0, 38.0]))
    end

    # A compiled tape chooses the side of the median again on each replay.
    for hook in (cdf_ad_safe, ccdf_ad_safe, pdf_ad_safe)
        f = p -> hook(loglogistic(p), 2.0)
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, [1.0, 3.0]))
        for p in ([1.0, 3.0], [5.0, 38.0], [5.0, 900.0], [0.001, 900.0])
            got = ReverseDiff.gradient!(similar(p), tape, p)
            @test got ≈ ForwardDiff.gradient(f, p)
            @test !any(isnan, got)
        end
    end

    # `Float32` powers overflow far sooner.
    for x in (100.0f0, 1.0f4), backend in (AutoForwardDiff(), AutoReverseDiff())
        for hook in (
                cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
                pdf_ad_safe, logpdf_ad_safe,
            )
            f = p -> hook(weibull(p), x)
            @test !any(isnan, DI.gradient(f, backend, Float32[100, 9.9]))
        end
    end
end

@testitem "ends of a shifted and scaled law on Mooncake" tags = [
    :ad, :mooncake, :mooncake_reverse, :mooncake_forward,
] begin
    using EpiAwareADTools, Distributions
    using ADTypes, ForwardDiff, Mooncake
    import DifferentiationInterface as DI

    backends = (
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
    )
    laws = (
        p -> Gamma(2.0, 1.0), p -> Gumbel(), p -> Beta(2.0, 2.0),
        # Ends that move with a parameter.
        p -> Uniform(p[3], p[4]),
    )
    p = [1.5, 0.5, 1.0, 4.0]
    for law in laws, sign in (1.0, -1.0), end_ in (minimum, maximum)
        q = [sign * p[1], p[2], p[3], p[4]]
        # An infinite end is left unused, and a clamp of it is flat.
        guarded(r) = (
            x = end_(r[1] * law(r) + r[2]);
            isfinite(x) ? x + r[1] : 2 * r[1] + r[2]
        )
        clamped(r) = min(max(end_(r[1] * law(r) + r[2]), -10.0), 10.0) + r[1]
        for f in (guarded, clamped), backend in backends
            @test DI.gradient(f, backend, q) ≈ ForwardDiff.gradient(f, q)
        end
        @test end_(q[1] * law(q) + q[2]) isa Float64
    end
end
