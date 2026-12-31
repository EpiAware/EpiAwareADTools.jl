# A sampler's extreme step can send an infinite cotangent into the matrix
# exponential. The gradient is then `NaN`, so that the step is rejected.
@testitem "matrix_exp gradients with a cotangent that is not finite" tags = [
    :ad, :reversediff, :reversediff_compiled, :mooncake_reverse,
    :enzyme_reverse,
] begin
    using EpiAwareADTools, ReverseDiff, Mooncake, Enzyme
    using DifferentiationInterface
    using EpiAwareADTools: matrix_exp, matrix_expm1, matrix_exp_scaled

    backends = (
        AutoReverseDiff(), AutoReverseDiff(; compile = true),
        AutoMooncake(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
    )
    # The entry whose logarithm is taken is exactly zero.
    zero_entry(f) = x -> log(f([-x[1] 0.0; 0.0 0.0])[1, 2])
    scaled(x) = log(matrix_exp_scaled([-x[1] 0.0; 0.0 0.0])[1][1, 2])
    squared(x) = log(matrix_exp_scaled([-x[1] 0.0; 0.0 3.0])[1][1, 2])

    losses = (
        zero_entry(matrix_exp), zero_entry(matrix_expm1), scaled, squared,
    )
    for f in losses, backend in backends
        value, grad = value_and_gradient(f, backend, [1.0])
        @test value == -Inf
        @test all(isnan, grad)
    end
end

# A stage much faster than the rest must not lose the slower rates, in the value
# or in the gradient.
@testitem "matrix_exp gradients with rates far apart" tags = [
    :ad, :forwarddiff, :reversediff, :reversediff_compiled, :mooncake_reverse,
    :mooncake_forward, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff, Mooncake
    using Enzyme
    using DifferentiationInterface
    using EpiAwareADTools: matrix_exp, matrix_exp_scaled

    backends = (
        AutoForwardDiff(), AutoReverseDiff(),
        AutoReverseDiff(; compile = true),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoEnzyme(; mode = Enzyme.Forward, function_annotation = Enzyme.Const),
    )
    function generator(a, s, t)
        o = zero(s)
        return [
            -a a o o o
            o -a a o o
            o o -s s o
            o o o -s s
            o o o o -s
        ] .* t
    end
    t, l = 43.7, 1.0e-15
    stiff(x) = generator(2 / l * one(x[1]), 1 / x[1], t)
    function scaled(x)
        E, logscale = matrix_exp_scaled(stiff(x))
        return log(E[1, 5] / x[1]) + logscale
    end
    plain(x) = log(matrix_exp(stiff(x))[1, 5] / x[1])
    right(x) = logpdf(Gamma(3, x[1]), t - l)

    m = [0.7312345]
    want = value_and_gradient(right, AutoForwardDiff(), m)
    for f in (scaled, plain), backend in backends
        value, grad = value_and_gradient(f, backend, m)
        @test value ≈ want[1] rtol = 1.0e-10
        @test grad ≈ want[2] rtol = 1.0e-10
    end
end

# Whether the rates are far apart is read from the values, so a compiled tape
# has to ask again on each replay.
@testitem "compiled tapes replay matrix_exp across rates far apart" tags = [
    :ad, :reversediff_compiled,
] begin
    using EpiAwareADTools, ReverseDiff
    using EpiAwareADTools: matrix_exp, matrix_exp_scaled

    # Two fast stages at rate `θ[1]`, then three slow ones at rate `θ[2]`.
    function built(θ)
        a, s, o = θ[1], θ[2], zero(θ[1])
        return [
            -a a o o o
            o -a a o o
            o o -s s o
            o o o -s s
            o o o o -s
        ]
    end
    plain(θ) = log(matrix_exp(built(θ))[1, 5])
    function scaled(θ)
        E, logscale = matrix_exp_scaled(built(θ))
        return log(E[1, 5]) + logscale
    end

    t = 43.7
    close_rates, far_apart = [2.0 * t, 1.37 * t], [2.0e15 * t, 1.37 * t]
    for f in (plain, scaled),
            (at, other) in
            ((close_rates, far_apart), (far_apart, close_rates))

        tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, other))
        replayed = ReverseDiff.gradient!(tape, at)
        @test replayed == ReverseDiff.gradient(f, at)
    end
    # For a long wait in the slow stages, `E[1, 5]` is `x^2 exp(-x) / 2`.
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(scaled, close_rates))
    @test ReverseDiff.gradient!(tape, far_apart)[2] ≈ 2 / far_apart[2] - 1
end

# The rules for `matrix_exp` and `matrix_expm1` differentiate through the
# exponential of a block matrix, which has to keep the slow rates too.
@testitem "matrix_expm1 slopes with rates far apart" tags = [
    :ad, :forwarddiff, :reversediff, :reversediff_compiled, :mooncake_reverse,
    :mooncake_forward, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff, Mooncake
    using Enzyme
    using DifferentiationInterface
    using EpiAwareADTools: matrix_expm1, cdf_ad_safe

    backends = (
        AutoForwardDiff(), AutoReverseDiff(),
        AutoReverseDiff(; compile = true),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoEnzyme(; mode = Enzyme.Forward, function_annotation = Enzyme.Const),
    )
    # Two fast stages with mean `l` in total, then `Gamma(3, m)`, which they
    # only delay by `l`.
    function chances(m, l, t)
        a, s, o = 2 / l * one(m), 1 / m, zero(m)
        S = [
            -a a o o o
            o -a a o o
            o o -s s o
            o o o -s s
            o o o o -s
        ]
        return -sum(matrix_expm1(S .* t)[1, :])
    end
    right(m, l, t) = cdf_ad_safe(Gamma(3, m), t - l)

    m = 0.7312345
    for l in (1.0e-9, 1.0e-12, 1.0e-15, 1.0e-30), t in (1.0, 2.5, 7.0)

        # The chance of one day, as a fit scores it.
        day(f) = x -> log(f(x[1], l, t + 1) - f(x[1], l, t))
        want = value_and_gradient(day(right), AutoForwardDiff(), [m])
        for backend in backends
            value, grad = value_and_gradient(day(chances), backend, [m])
            @test value ≈ want[1] rtol = 1.0e-10
            @test grad ≈ want[2] rtol = 1.0e-9
        end
    end

    # A tape recorded at rates close together asks again at rates far apart,
    # and the other way round.
    for (recorded, l) in ((1.0, 1.0e-12), (1.0e-12, 1.0))
        g(x) = log(chances(x[1], x[2], 2.5))
        tape = ReverseDiff.compile(
            ReverseDiff.GradientTape(g, [m, recorded])
        )
        replayed = ReverseDiff.gradient!(tape, [m, l])
        @test replayed == ReverseDiff.gradient(g, [m, l])
        l < 1.0e-6 && @test replayed[1] ≈
            ForwardDiff.derivative(x -> log(right(x, l, 2.5)), m) rtol =
            1.0e-9
    end
end
