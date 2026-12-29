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
