# A count law can put all its mass on one count, such as a Poisson with nothing
# expected on a closed day. The density there has a slope on every backend.
@testitem "count densities at a rate or chance of zero or one" tags = [
    :ad, :forwarddiff, :reversediff, :reversediff_compiled, :mooncake_reverse,
    :mooncake_forward, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools, Distributions, ForwardDiff, ReverseDiff, Mooncake
    using Enzyme
    using DifferentiationInterface
    using EpiAwareADTools: logpdf_ad_safe, pdf_ad_safe

    backends = (
        AutoForwardDiff(), AutoReverseDiff(),
        AutoReverseDiff(; compile = true),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoEnzyme(; mode = Enzyme.Forward, function_annotation = Enzyme.Const),
    )
    # The count law of a parameter, the count, the parameter, and the slopes of
    # the log density and of the density.
    cases = (
        (λ -> Poisson(λ), 0, 0.0, -1.0, -1.0),
        (p -> Binomial(5, p), 0, 0.0, -5.0, -5.0),
        (p -> Binomial(0, p), 0, 0.0, 0.0, 0.0),
    )
    for (law, k, θ, dlog, dpdf) in cases, backend in backends
        f(x) = logpdf_ad_safe(law(x[1]), k)
        g(x) = pdf_ad_safe(law(x[1]), k)
        @test value_and_gradient(f, backend, [θ]) == (0.0, [dlog])
        @test value_and_gradient(g, backend, [θ]) == (1.0, [dpdf])
    end

    # ForwardDiff cannot build a `Binomial` with a chance of exactly one.
    certain(x) = logpdf_ad_safe(Binomial(5, x[1]; check_args = false), 5)
    for backend in backends
        @test value_and_gradient(certain, backend, [1.0]) == (0.0, [5.0])
    end

    # A compiled tape replays away from the parameter it was recorded at.
    f(x) = logpdf_ad_safe(Poisson(x[1]), 0) +
        logpdf_ad_safe(Binomial(5, x[2]), 0)
    tape = ReverseDiff.compile(ReverseDiff.GradientTape(f, [0.0, 0.0]))
    @test ReverseDiff.gradient!(tape, [2.0, 0.5]) == [-1.0, -10.0]
end
