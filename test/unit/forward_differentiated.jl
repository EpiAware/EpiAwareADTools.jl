@testitem "forward_differentiated passes constants on as their values" begin
    using EpiAwareADTools: forward_differentiated, Constant
    using Distributions: Gamma, MixtureModel, cdf

    days = [1.0, 2.0]
    masses(d, x) = [cdf(d, t) for t in x]
    # A law in plain bits, one with arrays, and a function that captures.
    scale = 2.0
    scaled(d, x) = scale .* masses(d, x)
    mixture = MixtureModel([Gamma(2.0, 1.0), Gamma(3.0, 1.0)])
    for (f, d) in (
            (masses, Gamma(2.0, 1.0)), (masses, mixture),
            (scaled, Gamma(2.0, 1.0)),
        )
        @test forward_differentiated(f, d, Constant(days)) == f(d, days)
    end
end
