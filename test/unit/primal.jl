# Value-level unit tests for `primal`'s container contract. The per-backend
# strip methods and non-differentiability marks are pinned by the `:ad` items
# in `test/ad/primal.jl`; these pin what `primal` accepts and returns with no
# AD backend loaded.

@testitem "primal is the identity on a real and keeps its type" begin
    using EpiAwareADTools: primal

    @test primal(3.0) === 3.0
    @test primal(3.0f0) === 3.0f0
    @test primal(3) === 3
end

@testitem "primal strips containers elementwise and recursively" begin
    using EpiAwareADTools: primal

    @test primal((1.0, 2.0)) === (1.0, 2.0)
    @test primal(((1.0, 2.0), 3.0)) === ((1.0, 2.0), 3.0)
    # Arrays strip into a new container of the same shape, so a
    # vector-valued hyperparameter (a grid of integration nodes) is covered.
    @test primal([1.0, 2.0]) == [1.0, 2.0]
    @test primal([1.0 2.0; 3.0 4.0]) == [1.0 2.0; 3.0 4.0]
    @test size(primal([1.0 2.0; 3.0 4.0])) == (2, 2)
    @test primal(0.0:0.5:1.0) == [0.0, 0.5, 1.0]
    # Containers nest in either order.
    @test primal([(1.0, 2.0), (3.0, 4.0)]) == [(1.0, 2.0), (3.0, 4.0)]
    @test primal(([1.0, 2.0], 3.0)) == ([1.0, 2.0], 3.0)
end

@testitem "primal passes an absent bound through" begin
    using EpiAwareADTools: primal

    @test primal(nothing) === nothing
    @test primal((1.0, nothing)) === (1.0, nothing)
    @test primal([1.0, nothing]) == [1.0, nothing]
end

@testitem "primal_distribution rebuilds an interval truncation" begin
    using Distributions: Gamma, Exponential, Truncated, truncated, params, cdf
    using EpiAwareADTools: primal_distribution

    d = truncated(Gamma(2.0, 1.0), 0.0, 10.0)
    p = primal_distribution(d)
    @test p isa Truncated{Gamma{Float64}}
    @test params(p) === params(d)
    @test all(x -> cdf(p, x) == cdf(d, x), [0.5, 1.0, 3.0, 9.0, 12.0])

    # Single-parameter family: `params` is the Float64 TRIPLE (the
    # original report).
    e = truncated(Exponential(1.0), 0.0, 10.0)
    @test params(primal_distribution(e)) === (1.0, 0.0, 10.0)
end

@testitem "primal_distribution rebuilds a one-sided truncation" begin
    using Distributions: Gamma, Poisson, truncated, params, cdf
    using EpiAwareADTools: primal_distribution

    lo = truncated(Gamma(2.0, 1.0); lower = 1.0)
    @test primal_distribution(lo).upper === nothing
    @test params(primal_distribution(lo)) === (2.0, 1.0, 1.0, nothing)

    hi = truncated(Gamma(2.0, 1.0); upper = 5.0)
    @test primal_distribution(hi).lower === nothing

    # The original reproducer: an unbounded DISCRETE component.
    pois = truncated(Poisson(3.0); lower = 1)
    @test params(primal_distribution(pois)) === (3.0, 1.0, nothing)

    # A nested truncation collapses to intersected bounds, cdf unchanged.
    n = truncated(truncated(Gamma(2.0, 1.0); lower = 1.0); upper = 5.0)
    @test all(
        x -> cdf(primal_distribution(n), x) == cdf(n, x), [0.5, 2.0, 6.0]
    )
end

@testitem "primal_distribution rebuilds a censored distribution" begin
    using Distributions: Normal, Gamma, censored, truncated, cdf
    using EpiAwareADTools: primal_distribution

    for d in (
            censored(Normal(), 0.0, 1.0), censored(Normal(); lower = 0.0),
            censored(Normal(); upper = 1.0),
            censored(truncated(Gamma(2.0, 1.0); lower = 0.5), 1.0, 4.0),
        )
        p = primal_distribution(d)
        @test typeof(p) === typeof(d)
        @test all(x -> cdf(p, x) == cdf(d, x), [-1.0, 0.0, 0.5, 1.0, 3.0])
    end
end

@testitem "primal_distribution names the type it cannot rebuild" begin
    using Distributions: Categorical
    using EpiAwareADTools: primal_distribution

    @test_throws ArgumentError primal_distribution(
        Categorical(
            [
                0.2, 0.3,
                0.5,
            ]
        )
    )
    msg = try
        primal_distribution(Categorical([0.2, 0.3, 0.5]))
    catch err
        sprint(showerror, err)
    end
    @test occursin("Categorical", msg)
    @test occursin("primal_distribution", msg)
end

@testitem "primal_distribution rebuilds a duck-typed leaf" begin
    using Distributions
    using EpiAwareADTools: primal_distribution

    # Implements the univariate interface without subtyping
    # `UnivariateDistribution`, and its `params` round-trips through its
    # positional constructor.
    struct DuckLeaf{T <: Real}
        θ::T
    end
    Distributions.params(d::DuckLeaf) = (d.θ,)

    d = DuckLeaf(1.5)
    @test !(d isa UnivariateDistribution)
    @test primal_distribution(d) === d
end

@testitem "primal_distribution names a duck-typed leaf with no params" begin
    using EpiAwareADTools: primal_distribution

    struct DuckNoParams
        θ::Float64
    end

    @test_throws ArgumentError primal_distribution(DuckNoParams(1.0))
    msg = try
        primal_distribution(DuckNoParams(1.0))
    catch err
        sprint(showerror, err)
    end
    @test occursin("DuckNoParams", msg)
    @test occursin("primal_distribution", msg)
end

@testitem "primal_distribution rebuilds AffineDistribution and MixtureModel" begin
    using Distributions: Gamma, Beta, Normal, Binomial, LocationScale,
        AffineDistribution, MixtureModel, params, probs, components
    using ForwardDiff: Dual
    using EpiAwareADTools: primal_distribution

    aff = AffineDistribution(
        Dual{:t}(1.0, 1.0), Dual{:t}(2.0, 0.0), Gamma(Dual{:t}(2.5, 1.0), 1.5)
    )
    pa = primal_distribution(aff)
    @test pa isa AffineDistribution{Float64}
    @test pa == AffineDistribution(1.0, 2.0, Gamma(2.5, 1.5))

    aff_neg = AffineDistribution(1.0, -2.0, Binomial(5, Dual{:t}(0.3, 1.0)))
    pan = primal_distribution(aff_neg)
    @test pan == AffineDistribution(1.0, -2.0, Binomial(5, 0.3))

    mix = MixtureModel(
        [Gamma(Dual{:t}(2.0, 1.0), 1.5), Beta(Dual{:t}(2.0, 0.0), 3.0)],
        [Dual{:t}(0.4, 1.0), Dual{:t}(0.6, -1.0)],
    )
    pm = primal_distribution(mix)
    @test pm isa MixtureModel
    @test components(pm) == [Gamma(2.0, 1.5), Beta(2.0, 3.0)]
    @test probs(pm) ≈ [0.4, 0.6]
end

@testitem "primal_distribution of a mixture infers a concrete type" begin
    using EpiAwareADTools: primal_distribution, safe_partype
    using Distributions
    using ForwardDiff: ForwardDiff

    mixture(g, b) = MixtureModel(Union{typeof(g), typeof(b)}[g, b], [0.4, 0.6])
    plain = mixture(Gamma(2.0, 1.2), Beta(2.5, 2.0))
    dual = mixture(Gamma(ForwardDiff.Dual(2.0, 1.0), 1.2), Beta(2.5, 2.0))

    for m in (plain, dual)
        rebuilt = @inferred primal_distribution(m)
        @test isconcretetype(typeof(rebuilt))
        @test components(rebuilt) == [Gamma(2.0, 1.2), Beta(2.5, 2.0)]
        @test probs(rebuilt) == [0.4, 0.6]
    end
    @test safe_partype(plain) === Float64
    @test safe_partype(dual) <: ForwardDiff.Dual
    @inferred safe_partype(plain)
    @inferred quantile_ad_safe(plain, 0.5)
    @inferred cdf_ad_safe(plain, 0.5)
    @test quantile_ad_safe(plain, 0.5) ≈ quantile(plain, 0.5) rtol = 1.0e-12
end
