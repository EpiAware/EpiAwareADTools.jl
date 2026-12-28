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

@testitem "the typed route gives the value and gradient" begin
    using EpiAwareADTools: _value_and_gradient, _floats, _from_fields,
        Constant
    using Distributions: Gamma, Normal, truncated, censored, logpdf
    using ForwardDiff: ForwardDiff

    law(p) = censored(
        truncated(Normal(p[1], p[2]), p[3], 5.0); lower = -4.0
    )
    p = [1.4, 0.6, -5.0]
    d = law(p)
    x = 0.8
    # The floats of the law in field order, then those of the arguments.
    θ = [_floats(d)..., x]
    value, g = _value_and_gradient(logpdf, d, d, (x,))
    @test value == logpdf(d, x)
    rebuilt(v) = logpdf(_from_fields(d, v), v[end])
    @test collect(g) ≈ ForwardDiff.gradient(rebuilt, θ)

    # A point tied to a bound of the law takes one input at a time.
    g2 = Gamma(2.0, 1.5)
    bounded = truncated(g2; lower = 1.0, upper = 4.0)
    value, g = _value_and_gradient(logpdf, bounded, bounded, (4.0,))
    @test value == logpdf(bounded, 4.0)
    @test all(isfinite, g)

    # A constant argument and a law that is not differentiated.
    two(d, x, y) = logpdf(d, x) * y
    value, g = _value_and_gradient(two, nothing, g2, (Constant(2.0), 3.0))
    @test value == logpdf(g2, 2.0) * 3.0
    @test collect(g) == [logpdf(g2, 2.0)]
end
