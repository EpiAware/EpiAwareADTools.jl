# Value-level unit tests for the reparameterisation-trick helper pair
#: `fixed_draw` pins a draw as a constant realisation,
# `ad_eltype` resolves the type a parameter-dependent accumulator should be
# seeded at. `fixed_draw` delegates to `primal`, so its container contract is
# already pinned by `test/unit/primal.jl`; these tests cover the delegation
# itself plus the buffer footgun `ad_eltype` exists to avoid. Backend
# gradient coverage lives in the `:ad` scenarios under `test/ad/` (the
# "fixed_draw pinned realisation" / "ad_eltype seeds a differentiable
# buffer" ADFixtures scenarios).

@testitem "fixed_draw is the identity on a real and keeps its type" begin
    using EpiAwareADTools: fixed_draw

    @test fixed_draw(3.0) === 3.0
    @test fixed_draw(3.0f0) === 3.0f0
    @test fixed_draw(3) === 3
end

@testitem "fixed_draw strips a Dual draw to its primal value" begin
    using EpiAwareADTools: fixed_draw
    using ForwardDiff: Dual, value

    d = Dual(2.5, 1.0)
    z = fixed_draw(d)
    @test z === value(d)
    @test z isa Float64
end

@testitem "fixed_draw pins a container of draws elementwise" begin
    using EpiAwareADTools: fixed_draw

    @test fixed_draw([0.1, 0.4, 0.9]) == [0.1, 0.4, 0.9]
    @test fixed_draw((0.1, 0.4)) === (0.1, 0.4)
end

@testitem "ad_eltype resolves a plain real's own type" begin
    using EpiAwareADTools: ad_eltype

    @test ad_eltype(3.0) === Float64
    @test ad_eltype(3.0f0) === Float32
    @test ad_eltype(3) === Int
    @test zero(ad_eltype(3.0)) === 0.0
end

@testitem "ad_eltype promotes across a Tuple's element types" begin
    using EpiAwareADTools: ad_eltype

    @test ad_eltype((1.0, 2)) === Float64
    @test ad_eltype((1.0f0, 2.0)) === Float64
end

@testitem "ad_eltype resolves an AbstractArray's promoted element type" begin
    using EpiAwareADTools: ad_eltype

    @test ad_eltype([1.0, 2.0]) === Float64
    # A heterogeneous `Any`-eltype array still promotes via its elements.
    @test ad_eltype(Any[1.0, 2]) === Float64
    # An empty array has no elements to inspect, so falls back to its own
    # declared eltype.
    @test ad_eltype(Float64[]) === Float64
end

@testitem "ad_eltype resolves a Dual's own wrapper type" begin
    using EpiAwareADTools: ad_eltype
    using ForwardDiff: Dual

    d = Dual(2.0, 1.0)
    @test ad_eltype(d) === typeof(d)
    @test ad_eltype([d, Dual(1.0, 0.0)]) === typeof(d)
end

@testitem "ad_eltype seeds a buffer a plain Float64 zero cannot hold" begin
    using EpiAwareADTools: ad_eltype
    using ForwardDiff: Dual

    θ = [Dual(2.0, 1.0), 1.5]

    # The footgun `ad_eltype` exists to avoid: a `Vector{Float64}` cannot
    # hold a `Dual` written into it, so seeding a buffer at the wrong type
    # errors as soon as a differentiated term is combined with it.
    bad_buf = Vector{Float64}(undef, 1)
    @test_throws MethodError bad_buf[1] = θ[1] * 0.5 + θ[2]

    # Seeded at `ad_eltype(θ)`, the same write succeeds and carries the
    # derivative through.
    good_buf = Vector{ad_eltype(θ)}(undef, 1)
    good_buf[1] = θ[1] * 0.5 + θ[2]
    @test good_buf[1] == θ[1] * 0.5 + θ[2]
end

@testitem "safe_partype gives the parameter element type" begin
    using EpiAwareADTools: safe_partype
    using Distributions: Gamma, Normal
    using ForwardDiff: ForwardDiff

    struct _Wrapper{D, V}
        dist::D
        weights::V
        label::String
    end

    @test safe_partype(Gamma(2.0f0, 1.0f0)) === Float32
    @test safe_partype(2.5) === Float64
    @test safe_partype(3) === Int
    @test safe_partype([1.0f0, 2.0f0]) === Float32
    @test safe_partype(_Wrapper(Gamma(2.0, 1.0), [1.0f0], "a")) === Float64
    @test safe_partype(_Wrapper(Gamma(2.0f0, 1.0f0), [1.0f0], "a")) === Float32
    @test safe_partype(_Wrapper(nothing, nothing, "a")) === Float64

    d = ForwardDiff.Dual(1.0, 1.0)
    @test safe_partype(Normal(d, 1.0)) <: ForwardDiff.Dual
    @test safe_partype(_Wrapper(Normal(d, 1.0), [1.0], "a")) <: ForwardDiff.Dual
end

@testitem "safe_partype infers through wrappers of a mixture" begin
    using EpiAwareADTools: safe_partype
    using Distributions: Gamma, MixtureModel, truncated, censored
    using Test: @inferred

    # The weights are `Float64`, so the mixture is too.
    mixture = MixtureModel([Gamma(2.0f0, 1.0f0), Gamma(3.0f0, 1.0f0)])
    for d in (
            truncated(mixture; upper = 5.0f0), censored(mixture; upper = 5.0f0),
            2.0f0 * mixture + 1.0f0,
        )
        @test @inferred(safe_partype(d)) === Float64
    end
end

@testitem "safe_partype of a law with no partype method" begin
    using EpiAwareADTools: safe_partype
    using Distributions: ContinuousUnivariateDistribution, truncated
    using ForwardDiff: ForwardDiff
    using Test: @inferred
    import SurvivalDistributions as SD

    struct _NoPartype{T <: Real} <: ContinuousUnivariateDistribution
        rate::T
        count::Int
    end
    struct _Holds{D} <: ContinuousUnivariateDistribution
        dist::D
    end

    dual = ForwardDiff.Dual(1.5, 1.0)
    D = typeof(dual)
    @test @inferred(safe_partype(_NoPartype(dual, 2))) === D
    @test @inferred(safe_partype(_Holds(_NoPartype(dual, 2)))) === D
    @test safe_partype(_NoPartype(big"1.5", 2)) === BigFloat
    @test safe_partype(_NoPartype(2, 2)) === Float64
    gg = SD.GeneralizedGamma(dual, 2.0, 1.3)
    @test @inferred(safe_partype(gg)) === D
    @test safe_partype(truncated(gg; upper = 5.0)) === D
end

@testitem "safe_partype of values and chances of different types" begin
    using EpiAwareADTools: safe_partype
    using Distributions: DiscreteNonParametric, truncated
    using ForwardDiff: ForwardDiff
    using Test: @inferred

    half = ForwardDiff.Dual(0.5, 1.0)
    D = typeof(half)
    for values in (0:1, [0.0, 1.0], Float32[0, 1])
        d = DiscreteNonParametric(values, [half, 1 - half])
        @test @inferred(safe_partype(d)) === D
        @test safe_partype(truncated(d; upper = 1)) === D
    end
    @test safe_partype(DiscreteNonParametric(0:1, big"0.5" * [1, 1])) ===
        BigFloat
end

@testitem "safe_partype infers for laws that hold other laws" begin
    using EpiAwareADTools: safe_partype
    using Distributions
    using ForwardDiff: Dual

    # Wrappers with no `partype` method of their own, so their fields are read.
    struct Wrap{D} <: ContinuousUnivariateDistribution
        d::D
        k::Int
    end
    struct Pair2{A, B} <: ContinuousUnivariateDistribution
        a::A
        b::B
    end
    function shapes(g)
        l = LogNormal(0.0, 1.0)
        chain = foldl((d, _) -> Wrap(d, 1), 1:6; init = g)
        return (
            chain,
            # Two fields that each hold laws.
            Pair2(Pair2(g, l), Pair2(Wrap(g, 1), Pair2(1.0, l))),
            # An affine law inside a wrapper.
            Wrap(Wrap(g, 1) * 2.0, 1),
            # A mixture inside a wrapper.
            Wrap(Pair2(Wrap(MixtureModel([g, g]), 1), l), 1),
        )
    end
    d = Dual(2.0, 1.0)
    for (law, T) in ((Gamma(2.0, 1.0), Float64), (Gamma(d, one(d)), typeof(d)))
        for shape in shapes(law)
            @test @inferred(safe_partype(shape)) === T
        end
    end
end

@testitem "safe_partype returns a type, as its inactive rule assumes" begin
    using EpiAwareADTools: safe_partype
    using Distributions
    using ForwardDiff: Dual

    one = Dual(1.0, 1.0)
    laws = (
        Gamma(one, 2.0), truncated(Normal(one, 1.0); upper = 2.0),
        MixtureModel([Gamma(one, 1.0), Gamma(2one, 1.0)]),
        2.0 * Gamma(one, 1.0) + 1.0,
    )
    for d in laws
        @test safe_partype(d) isa Type
        @test only(Base.return_types(safe_partype, (typeof(d),))) <: Type
    end
end
