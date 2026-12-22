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
    using EpiAwareADTools: forward_differentiated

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
