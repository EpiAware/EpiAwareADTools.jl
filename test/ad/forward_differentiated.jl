# `forward_differentiated` is one rule on each reverse backend, and
# `nondifferentiable` one node on a ReverseDiff tape. Each is compared with
# ForwardDiff.

@testitem "compiled ReverseDiff tapes replay forward_differentiated" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    using EpiAwareADTools: forward_differentiated

    masses(d, x) = map(t -> cdf_ad_safe(d, t), x)
    function branch(d, x)
        return x > mean(d) ? logccdf_ad_safe(d, x) : logcdf_ad_safe(d, x)
    end
    mixture(θ) = MixtureModel(
        [Normal(μ, 1.0) for μ in θ], fill(1 / length(θ), length(θ))
    )
    days = collect(1.0:30.0)
    cases = (
        (
            θ -> sum(
                forward_differentiated(masses, LogNormal(θ[1], θ[2]), days)
            ),
            [[1.0, 0.5], [2.5, 0.3]],
        ),
        (
            θ -> forward_differentiated(branch, Gamma(θ[1], θ[2]), θ[3]),
            [[2.0, 1.0, 0.5], [2.0, 1.0, 9.0], [6.0, 2.0, 9.0]],
        ),
        (
            θ -> sum(forward_differentiated(masses, Gamma(2.0, 1.0), θ)),
            [collect(0.5:0.5:6.0), collect(1.0:1.0:12.0)],
        ),
        # An array parameter longer than one `ForwardDiff` chunk.
        (
            θ -> forward_differentiated(logpdf_ad_safe, mixture(θ), 0.3),
            [collect(range(-2, 2, 25)), collect(range(0, 5, 25))],
        ),
    )
    for (f, points) in cases
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, first(points)))
        for θ in points
            result = ReverseDiff.DiffResults.GradientResult(θ)
            ReverseDiff.gradient!(result, tape, θ)
            @test ReverseDiff.DiffResults.value(result) ≈ f(θ)
            @test ReverseDiff.DiffResults.gradient(result) ≈
                ForwardDiff.gradient(f, θ)
        end
    end
end

@testitem "forward_differentiated on Enzyme and Mooncake" tags = [
    :ad, :enzyme_reverse, :mooncake_reverse,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff
    using ADTypes, Enzyme, Mooncake
    import DifferentiationInterface as DI
    using EpiAwareADTools: forward_differentiated, Constant

    masses(d, x) = map(t -> cdf_ad_safe(d, t), x)
    point(d, x) = cdf_ad_safe(d, x)
    law(θ) = Gamma(θ[1], θ[2])
    functions = (
        θ -> sum(forward_differentiated(masses, law(θ), 1:30)),
        θ -> (m = forward_differentiated(masses, law(θ), 1:30); m[1] * m[30]),
        θ -> forward_differentiated(point, law(θ), θ[3]),
        θ -> sum(forward_differentiated(masses, law(θ), collect(1.0:30.0))),
        θ -> sum(
            forward_differentiated(
                masses, truncated_ad_safe(law(θ); upper = 40.0), 1:30
            )
        ),
        θ -> (
            c = θ[3]; forward_differentiated(
                (d, x) -> c * cdf_ad_safe(d, x), law(θ), 2.0
            )
        ),
        θ -> sum(
            forward_differentiated(masses, law(θ), Constant(collect(1.0:30.0)))
        ),
        # A law that stores something other than its parameters.
        θ -> forward_differentiated(
            logpdf_ad_safe, InverseGamma(θ[1], θ[2]), 0.7
        ),
        θ -> forward_differentiated(
            quantile_ad_safe, InverseGamma(θ[1], θ[2]), 0.6
        ),
    )
    backends = (
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoMooncake(; config = nothing),
    )
    θ = [2.0, 1.5, 4.0]
    for f in functions, backend in backends
        @test DI.gradient(f, backend, θ) ≈ ForwardDiff.gradient(f, θ)
    end
end

# A law held in arrays has no rule, so the call is differentiated as usual, and
# data handed to it must not need runtime activity.
@testitem "forward_differentiated takes data on strict Enzyme" tags = [
    :ad, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff
    using ADTypes, Enzyme
    import DifferentiationInterface as DI
    using EpiAwareADTools: forward_differentiated, Constant

    struct TwoLaws{A, B}
        a::A
        b::B
    end
    const days = [5.0, 8.0]
    batch(d, x) = logpdf.(Ref(d.a), x) .+ logpdf.(Ref(d.b), x)
    # The batch and a function after it, as a wrapper package passes them.
    apply(d, x, g) = g(d, x)
    law(θ) = TwoLaws(
        MixtureModel(
            [LogNormal(θ[1], 0.5), LogNormal(θ[2], 0.6)], [0.3, 0.7]
        ),
        Gamma(2.0, 1.5)
    )
    functions = (
        θ -> sum(forward_differentiated(apply, law(θ), days, batch)),
        θ -> sum(forward_differentiated(apply, law(θ), Constant(days), batch)),
    )
    θ = [1.5, 1.0]
    for f in functions, mode in (Enzyme.Reverse, Enzyme.Forward)
        backend = AutoEnzyme(; mode, function_annotation = Enzyme.Const)
        @test DI.gradient(f, backend, θ) ≈ ForwardDiff.gradient(f, θ)
    end
end

@testitem "hooks on a law that map_params cannot rebuild" tags = [
    :ad, :reversediff,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    import Distributions: cdf, logpdf, params

    struct Wrapped{D} <: ContinuousUnivariateDistribution
        inner::D
    end
    params(d::Wrapped) = params(d.inner)
    Base.minimum(d::Wrapped) = minimum(d.inner)
    Base.maximum(d::Wrapped) = maximum(d.inner)
    cdf(d::Wrapped, x::Real) = cdf_ad_safe(d.inner, x)
    logpdf(d::Wrapped, x::Real) = logpdf_ad_safe(d.inner, x)

    f(θ) = begin
        d = Wrapped(Gamma(θ[1], θ[2]))
        return cdf_ad_safe(d, 2.0) + logpdf_ad_safe(d, 2.0) +
            cdf_ad_safe(d, 0.0)
    end
    θ = [2.0, 1.5]
    @test ReverseDiff.gradient(f, θ) ≈ ForwardDiff.gradient(f, θ)
end

@testitem "an end that cannot be rebuilt errors only if it would give NaN" tags = [
    :ad, :reversediff,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    # No `params` and no `map_params` method, so it cannot be rebuilt.
    struct Bare{D} <: ContinuousUnivariateDistribution
        inner::D
    end
    Base.minimum(d::Bare) = minimum(d.inner)
    Base.maximum(d::Bare) = maximum(d.inner)
    Distributions.insupport(d::Bare, x::Real) = insupport(d.inner, x)
    Distributions.logcdf(d::Bare, x::Real) = logcdf(d.inner, x)

    θ = [2.0, 0.8]
    f(build) = θ -> logcdf_ad_safe(Bare(build(θ)), 2.0)

    # An infinite end that moves with the scale.
    scaled = f(θ -> θ[1] + θ[2] * Logistic(0.0, 1.0))
    @test_throws ArgumentError ReverseDiff.gradient(scaled, θ)

    # Infinite ends that are constants, and finite ends that move.
    for build in (θ -> Logistic(θ[1], θ[2]), θ -> Uniform(θ[2], 3θ[1]))
        g = f(build)
        @test ReverseDiff.gradient(g, θ) ≈ ForwardDiff.gradient(g, θ)
    end
end

@testitem "compiled ReverseDiff tapes replay held values" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, ForwardDiff, ReverseDiff
    using EpiAwareADTools: nondifferentiable

    cases = (
        θ -> nondifferentiable(abs2)(θ[1]) * θ[1],
        θ -> sum(nondifferentiable(x -> 2 .* x)(θ) .* θ),
        θ -> (a = θ[2]; nondifferentiable(x -> x * a)(θ[1]) * θ[1]),
        θ -> (a = θ; nondifferentiable(() -> sum(abs2, a))() * θ[1]),
        function (θ)
            M = [θ[1] θ[2]; θ[2] θ[1]]
            return sum(nondifferentiable(x -> abs.(x))(M)) * θ[1]
        end,
    )
    points = ([1.0, 2.0], [2.0, 3.0], [5.0, 0.5])
    for f in cases
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, first(points)))
        for θ in points
            result = ReverseDiff.DiffResults.GradientResult(θ)
            ReverseDiff.gradient!(result, tape, θ)
            @test ReverseDiff.DiffResults.value(result) ≈ f(θ)
            @test ReverseDiff.DiffResults.gradient(result) ≈
                ForwardDiff.gradient(f, θ)
        end
    end

    # A window edge is recomputed, with no error and no derivative.
    edge(θ) = nondifferentiable(x -> x / 2)(θ[1]) * θ[2]
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(edge, [1.0, 2.0]))
    @test ReverseDiff.gradient!(zeros(2), tape, [8.0, 3.0]) == [0.0, 4.0]

    # A flag that would change is an error.
    flag(θ) = nondifferentiable(x -> x > 1.5)(θ[1]) ? θ[2] : 2θ[2]
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(flag, [1.0, 2.0]))
    @test ReverseDiff.gradient!(zeros(2), tape, [1.2, 3.0]) == [0.0, 2.0]
    @test_throws "a result of" ReverseDiff.gradient!(
        zeros(2), tape, [2.5, 3.0]
    )

    # A count may be allowed to shrink, keeping the recorded one.
    count_of = nondifferentiable(x -> ceil(Int, x); accept = >=)
    sized(θ) = count_of(θ[1]) * θ[2]
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(sized, [3.0, 2.0]))
    @test ReverseDiff.gradient!(zeros(2), tape, [1.0, 2.0]) == [0.0, 3.0]
    @test_throws "Record the tape again" ReverseDiff.gradient!(
        zeros(2), tape, [4.5, 2.0]
    )

    # The numbers in a tuple are recomputed, and its count is held.
    pair = nondifferentiable(x -> (sum(x), 2 .* x, length(x)))
    function both(θ)
        total, doubled, n = pair(θ)
        return total * θ[1] + sum(doubled .* θ) + n
    end
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(both, [1.0, 2.0]))
    for θ in ([2.0, 5.0], [0.5, 0.25])
        @test ReverseDiff.gradient!(zeros(2), tape, θ) ≈
            ForwardDiff.gradient(both, θ)
    end
end

@testitem "compiled ReverseDiff tapes replay the hooks far from recording" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    hooks = (
        cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe,
        pdf_ad_safe, logpdf_ad_safe,
    )
    # Each pair of points is far apart, with a branch of the kernel or an edge
    # of the support between them. The shift in `θ[3]` moves the days.
    days = collect(1.0:12.0)
    cases = (
        (θ -> Gamma(θ[1], θ[2]), [8.0, 3.0, 0.5], [0.4, 0.2, 2.5]),
        (θ -> LogNormal(θ[1], θ[2]), [3.0, 0.2, 0.5], [-1.0, 1.5, 4.5]),
        (θ -> Uniform(θ[1], θ[2]), [0.1, 20.0, 0.3], [4.2, 6.7, 0.4]),
        (θ -> TDist(θ[1] + θ[2]), [2.0, 1.0, 0.5], [30.0, 10.0, 20.0]),
        (
            θ -> truncated_ad_safe(Gamma(θ[1], θ[2]); upper = 9.5),
            [6.0, 1.0, 0.5], [0.5, 0.5, 4.5],
        ),
        # A scaled or shifted count, where the counts below a point move.
        (θ -> θ[1] * Poisson(θ[2]), [0.8, 2.0, 0.3], [1.2, 3.0, 0.4]),
        (θ -> Poisson(θ[2]) - θ[1], [0.8, 4.0, 0.3], [2.4, 3.0, 0.2]),
        # A negative scale takes its own branch.
        (θ -> -θ[1] * Poisson(θ[2]) + 15.0, [0.8, 2.0, 0.3], [1.2, 3.0, 0.4]),
        (
            θ -> truncated_ad_safe(θ[1] * Poisson(θ[2]), nothing, 15.0),
            [0.8, 2.0, 0.3], [1.2, 3.0, 0.4],
        ),
    )
    for (law, first_point, far_point) in cases, hook in hooks
        f(θ) = sum(t -> hook(law(θ), t - θ[3]), days)
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, first_point))
        result = ReverseDiff.DiffResults.GradientResult(far_point)
        ReverseDiff.gradient!(result, tape, far_point)
        @test ReverseDiff.DiffResults.value(result) ≈ f(far_point)
        expected = ForwardDiff.gradient(f, far_point)
        # A log density off the support has no gradient to compare.
        if all(isfinite, expected)
            @test ReverseDiff.DiffResults.gradient(result) ≈ expected
        end
    end
end

@testitem "a compiled tape replays a law whose constructor computes" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ReverseDiff
    using EpiAwareADTools: forward_differentiated
    import EpiAwareADTools: map_params

    struct Summed{T <: Real} <: ContinuousUnivariateDistribution
        a::T
        b::T
        total::T
    end
    Summed(a, b) = Summed(promote(a, b, a + b)...)
    map_params(g, d::Summed) = Summed(g(d.a), g(d.b))
    Distributions.cdf(d::Summed, x::Real) = 1 - exp(-x / d.total)

    f(p) = forward_differentiated((d, t) -> cdf(d, t), Summed(p[1], p[2]), 2.0)
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, [1.0, 2.0]))
    g = ReverseDiff.gradient!(zeros(2), tape, [2.0, 3.0])
    @test g ≈ fill(-2 / 25 * exp(-2 / 5), 2)
end

@testitem "a compiled tape refuses to replay captured values" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    using EpiAwareADTools: forward_differentiated

    # A law whose survival is raised by a fitted effect it holds as a function.
    struct Modified{D, F} <: ContinuousUnivariateDistribution
        d::D
        effect::F
    end
    Distributions.cdf(m::Modified, x::Real) =
        1 - ccdf(m.d, x)^exp(m.effect(x))

    modified(p) = Modified(LogNormal(p[1], p[2]), t -> p[3] * t)
    held(p) = forward_differentiated(cdf, modified(p), 2.0)
    captured(p) = forward_differentiated(
        (d, x) -> p[3] * cdf(d, x), LogNormal(p[1], p[2]), 2.0
    )
    p, q = [2.0, 1.0, 0.5], [0.8, 0.4, 0.2]
    for f in (held, captured)
        @test ReverseDiff.gradient(f, q) ≈ ForwardDiff.gradient(f, q)
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, p))
        @test_throws "map_params" ReverseDiff.gradient!(zeros(3), tape, q)
    end

    # Captured data is not on the tape, and the call replays.
    weights = [0.5, 2.0]
    data(p) = forward_differentiated(
        (d, x) -> weights[1] * cdf(d, x), LogNormal(p[1], p[2]), 2.0
    )
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(data, p[1:2]))
    @test ReverseDiff.gradient!(zeros(2), tape, q[1:2]) ≈
        ForwardDiff.gradient(data, q[1:2])
end

@testitem "forward_differentiated keeps one number type" tags = [:ad] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    using EpiAwareADTools: forward_differentiated
    import EpiAwareADTools: map_params

    # A law whose two numbers must have the same type, as a rule's pass must
    # keep them when one is fitted and the other fixed.
    struct OneType{T <: Real} <: ContinuousUnivariateDistribution
        shape::T
        scale::T
    end
    map_params(g, m::OneType) = OneType(g(m.shape), g(m.scale))
    total(m, x) = sum(t -> cdf(Weibull(m.shape, m.scale), t), x)

    # A fixed number of the law, and of an array argument, next to fitted ones.
    law(θ) = OneType(θ[1], oftype(θ[1], 2.0))
    f(θ) = forward_differentiated(total, law(θ), [θ[2], oftype(θ[2], 1.0)])
    g(θ) = total(law(θ), [θ[2], oftype(θ[2], 1.0)])
    θ = [1.5, 0.7]
    want = ForwardDiff.gradient(g, θ)
    @test ReverseDiff.gradient(f, θ) ≈ want
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, θ))
    @test ReverseDiff.gradient!(zeros(2), tape, θ) ≈ want
end

# A law number can be tied with another number too, such as a `0` that the law
# tests with `iszero`, which a pass that gives it partials does not see.
@testitem "forward_differentiated keeps ties among a law's numbers" tags = [
    :ad,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    using EpiAwareADTools: forward_differentiated
    import EpiAwareADTools: map_params

    # `a` and `b` are equal, so both branches give the same value.
    struct Switch{T <: Real} <: ContinuousUnivariateDistribution
        a::T
        b::T
        c::T
        bound::T
    end
    Switch(a, b, c, bound) = Switch(promote(a, b, c, bound)...)
    map_params(g, m::Switch) = Switch(g(m.a), g(m.b), g(m.c), g(m.bound))
    mass(m, x) = iszero(m.c) ? m.a * x : m.b * x

    # The point equals a number of the law.
    f(θ) = forward_differentiated(
        mass, Switch(θ[1], θ[2], θ[3], θ[4]), 2.0
    )
    θ = [1.5, 1.5, 0.0, 2.0]
    want = [2.0, 0.0, 0.0, 0.0]
    @test ReverseDiff.gradient(f, θ) == want
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, θ))
    @test ReverseDiff.gradient!(zeros(4), tape, θ) == want
end

# `truncated` picks a formula for the mass it keeps from the parameters, which
# a compiled tape repeats. Where that goes wrong the replay says so.
@testitem "compiled tapes refuse a stale truncation mass" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    using EpiAwareADTools: forward_differentiated

    law(θ) = truncated(Normal(θ[1], 0.3), 0.0, 1.0)
    safe(θ) = truncated_ad_safe(Normal(θ[1], 0.3), 0.0, 1.0)
    at(build) = θ -> forward_differentiated(logpdf, build(θ), θ[2])
    p, far = [0.5, 0.4], ([5.0, 0.4], [-4.0, 0.4])

    tape = ReverseDiff.compile(ReverseDiff.GradientTape(at(law), p))
    @test ReverseDiff.gradient!(zeros(2), tape, p) ≈
        ForwardDiff.gradient(at(law), p)
    for θ in far
        @test_throws "truncated_ad_safe" ReverseDiff.gradient!(
            zeros(2), tape, θ
        )
    end

    tape = ReverseDiff.compile(ReverseDiff.GradientTape(at(safe), p))
    for θ in (p, far...)
        @test ReverseDiff.gradient!(zeros(2), tape, θ) ≈
            ForwardDiff.gradient(at(safe), θ)
    end
end

@testitem "a plain truncated gamma names truncated_ad_safe" tags = [:ad] begin
    using EpiAwareADTools, Distributions, ReverseDiff

    f(θ) = truncated(Gamma(θ[1], θ[2]); upper = 30.0).ucdf
    err = try
        ReverseDiff.gradient(f, [2.0, 1.5])
    catch e
        e
    end
    @test err isa MethodError
    @test occursin("truncated_ad_safe", sprint(showerror, err))
end

# Ties of each kind, recorded on either side and replayed across. A pass with
# one input at a time gives the convention to match.
@testitem "forward_differentiated settles ties as one input at a time" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    using EpiAwareADTools: forward_differentiated, Constant
    import EpiAwareADTools: map_params

    # A rate that is `a` up to `brk`, which is fixed data, and `b` after it.
    struct Step{T <: Real} <: ContinuousUnivariateDistribution
        a::T
        b::T
        brk::T
    end
    Step(a, b, brk) = Step(promote(a, b, brk)...)
    map_params(g, m::Step) = Step(g(m.a), g(m.b), g(m.brk))
    hazard(m, x) = x <= m.brk ? m.a * x : m.a * m.brk + m.b * (x - m.brk)
    total(m, days, y) = sum(t -> hazard(m, t), days) + hazard(m, y)

    # A rate `a` capped at a fixed number, `brk`, which the two can tie on.
    struct Capped{T <: Real} <: ContinuousUnivariateDistribution
        a::T
        b::T
        brk::T
    end
    Capped(a, b, brk) = Capped(promote(a, b, brk)...)
    map_params(g, m::Capped) = Capped(g(m.a), g(m.b), g(m.brk))
    capped(m, x) = (m.a <= m.brk ? m.a : m.brk) * m.b * x

    one_at_a_time(f, θ) = ForwardDiff.gradient(
        f, θ, ForwardDiff.GradientConfig(f, θ, ForwardDiff.Chunk{1}())
    )
    days = [1.0, 2.0, 3.0]
    cases = (
        # A fitted rate tied with a fixed number of the law.
        (
            θ -> forward_differentiated(
                capped, Capped(θ[1], θ[2], 2.0), θ[3]
            ),
            θ -> capped(Capped(θ[1], θ[2], oftype(θ[1], 2.0)), θ[3]),
            [[2.0, 1.5, 0.7], [1.3, 1.5, 0.7], [2.7, 1.5, 0.7]],
        ),
        # A break fixed on a whole day, with a fitted point.
        (
            θ -> forward_differentiated(
                total, Step(θ[1], θ[2], 2.0), Constant(days), θ[3]
            ),
            θ -> total(Step(θ[1], θ[2], oftype(θ[1], 2.0)), days, θ[3]),
            [[0.5, 1.5, 2.5], [0.5, 1.5, 2.0], [0.5, 1.5, 1.0]],
        ),
        # A fitted break, tied with data, with the point, or with a rate.
        (
            θ -> forward_differentiated(
                total, Step(θ[1], θ[2], θ[3]), Constant(days), θ[4]
            ),
            θ -> total(Step(θ[1], θ[2], θ[3]), days, θ[4]),
            [
                [0.5, 1.5, 2.5, 0.7], [0.5, 1.5, 2.0, 0.7],
                [0.5, 1.5, 1.7, 1.7], [1.5, 1.5, 1.5, 2.2],
            ],
        ),
    )
    for (ruled, plain, points) in cases, recorded in points
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(ruled, recorded))
        for θ in points
            want = one_at_a_time(plain, θ)
            @test ReverseDiff.gradient(ruled, θ) ≈ want
            @test ReverseDiff.gradient!(similar(θ), tape, θ) ≈ want
        end
        # Away from every tie, against finite differences too.
        θ = recorded .+ 0.0137 .* (1:length(recorded))
        h = 1.0e-6
        fd = map(eachindex(θ)) do i
            e = [j == i ? h : 0.0 for j in eachindex(θ)]
            (plain(θ .+ e) - plain(θ .- e)) / 2h
        end
        @test ReverseDiff.gradient!(similar(θ), tape, θ) ≈ fd rtol = 1.0e-6
        @test ReverseDiff.gradient(ruled, θ) ≈ fd rtol = 1.0e-6
    end
end

@testitem "forward_differentiated number route: ties and types" tags = [
    :ad, :enzyme_reverse, :mooncake_reverse,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff
    using ADTypes, Enzyme, Mooncake
    import DifferentiationInterface as DI
    using EpiAwareADTools: forward_differentiated, Constant,
        _value_and_gradient

    point(d, x) = cdf_ad_safe(d, x)
    density(d, x) = logpdf_ad_safe(d, x)
    two(d, x, y) = x * cdf_ad_safe(d, y) + y
    law(θ) = truncated_ad_safe(
        Gamma(θ[1], θ[2]); lower = θ[3], upper = θ[4]
    )
    θ = [2.0, 1.5, 1.0, 4.0]
    functions = (
        # A point tied to a bound of the law, or to a constant.
        θ -> forward_differentiated(point, law(θ), θ[4]),
        θ -> forward_differentiated(point, law(θ), θ[3]),
        θ -> forward_differentiated(point, law(θ), 4.0),
        θ -> forward_differentiated(two, Gamma(θ[1], θ[2]), θ[3], θ[4]),
        θ -> forward_differentiated(point, Gamma(θ[1], θ[2]), Constant(2.0)),
        θ -> forward_differentiated(point, Gamma(2.0, 1.0), θ[3]),
        θ -> forward_differentiated(density, Gamma(θ[1], θ[2]), -1.0),
    )
    backends = (
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoMooncake(; config = nothing),
    )
    for f in functions, backend in backends
        @test DI.gradient(f, backend, θ) ≈ ForwardDiff.gradient(f, θ)
    end

    narrow = Float32[2.0, 1.5, 0.7]
    f(θ) = forward_differentiated(density, Gamma(θ[1], θ[2]), θ[3])
    for backend in backends
        g = DI.gradient(f, backend, narrow)
        @test eltype(g) == Float32
        @test g ≈ ForwardDiff.gradient(f, narrow)
    end

    # The route allocates nothing that depends on a type found at run time.
    d = law(θ)
    @inferred _value_and_gradient(point, d, d, (2.0,))

    # Laws nested two and three deep, which the rule must infer for Enzyme to
    # take it.
    nested(θ) = censored(
        truncated(Normal(θ[1], θ[2]), -5.0, 5.0); lower = -4.0
    )
    shifted(θ) = θ[3] * truncated(Normal(θ[1], θ[2]), -5.0, 5.0) + 1.0
    p = [1.4, 0.6, 2.0]
    deeper(θ) = censored(shifted(θ); lower = -4.0)
    for make in (nested, shifted, deeper), backend in backends
        f = q -> forward_differentiated(logpdf, make(q), 0.8)
        @test DI.gradient(f, backend, p) ≈ ForwardDiff.gradient(f, p)
        @inferred _value_and_gradient(logpdf, make(p), make(p), (0.8,))
    end
end

@testitem "second derivatives through forward_differentiated say so" tags = [
    :ad, :enzyme_reverse, :mooncake_reverse,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff
    using ADTypes, Enzyme, Mooncake
    import DifferentiationInterface as DI
    using EpiAwareADTools: forward_differentiated

    functions = (
        p -> quantile_ad_safe(Gamma(p[1], p[2]), 0.6),
        p -> forward_differentiated(logpdf_ad_safe, Gamma(p[1], p[2]), 0.7),
    )
    backends = (
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoMooncake(; config = nothing),
    )
    p = [1.4, 0.6]
    for f in functions, backend in backends
        so = DI.SecondOrder(backend, AutoForwardDiff())
        @test_throws "Use ForwardDiff over ForwardDiff" DI.hessian(f, so, p)
    end
    for f in functions
        @test all(isfinite, ForwardDiff.hessian(f, p))
    end
end

@testitem "forward_differentiated takes constants that are not floats" tags = [
    :ad, :enzyme_reverse, :mooncake_reverse,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff
    using ADTypes, Enzyme, Mooncake
    import DifferentiationInterface as DI
    using EpiAwareADTools: forward_differentiated
    import Distributions: logpdf

    struct Offset{D, C} <: ContinuousUnivariateDistribution
        inner::D
        offset::C
    end
    logpdf(d::Offset, x::Real) = logpdf(d.inner, x + d.offset)

    laws = (
        (p -> Gamma(p[1], p[2]), 1 // 2),
        (p -> Gamma(p[1], p[2]), π),
        (p -> Offset(Gamma(p[1], p[2]), 1 // 2), 0.7),
        (p -> Offset(Gamma(p[1], p[2]), π), 0.7),
    )
    backends = (
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoMooncake(; config = nothing),
    )
    p = [1.4, 0.6]
    for (law, x) in laws, backend in backends
        f = q -> forward_differentiated(logpdf, law(q), x)
        @test DI.gradient(f, backend, p) ≈ ForwardDiff.gradient(f, p)
    end
end

@testitem "a shifted or scaled count stays on whole numbers when rebuilt" tags = [
    :ad, :reversediff,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff
    using EpiAwareADTools: forward_differentiated

    # A caller, such as a convolution, sums over the points of a law whose
    # values are whole numbers and integrates otherwise.
    mass(law, x) = eltype(typeof(law)) <: Integer ? pdf(law, x) : 0.0
    for law in (
            θ -> 3 + Poisson(θ), θ -> 2 * Poisson(θ),
            θ -> 3 + Binomial(9, θ / 4),
        )
        f(θ) = forward_differentiated(mass, law(θ[1]), 6.0)
        @test ReverseDiff.gradient(f, [2.0]) ≈ ForwardDiff.gradient(f, [2.0])
    end
end

@testitem "a compiled ReverseDiff tape refuses a scale of the other sign" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff

    for hook in (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe),
            recorded in ([0.3, 1.4, 5.0], [0.3, -1.4, 5.0])

        f(θ) = hook(θ[1] + θ[2] * TDist(θ[3]), 1.0)
        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, recorded))
        same = [0.5, 1.5 * recorded[2], 4.0]
        @test ReverseDiff.gradient!(similar(same), tape, same) ≈
            ForwardDiff.gradient(f, same)
        other = [0.5, -recorded[2], 4.0]
        @test_throws ArgumentError ReverseDiff.gradient!(
            similar(other), tape, other
        )
    end

    # A scale worked out from the numbers on the tape, not one of them.
    g(θ) = cdf_ad_safe(θ[1] + (θ[2] - θ[3]) * TDist(5.0), 1.0)
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(g, [0.3, 2.0, 0.6]))
    same = [0.5, 3.0, 1.0]
    @test ReverseDiff.gradient!(similar(same), tape, same) ≈
        ForwardDiff.gradient(g, same)
    @test_throws ArgumentError ReverseDiff.gradient!(
        zeros(3), tape, [0.5, 1.0, 3.0]
    )
end
