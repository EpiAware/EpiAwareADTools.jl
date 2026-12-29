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
