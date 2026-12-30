@testitem "map_params rebuilds laws around new parameters" begin
    using EpiAwareADTools: map_params
    using Distributions

    laws = (
        Gamma(2.0, 1.5), Erlang(2, 1.5), Binomial(10, 0.3),
        NegativeBinomial(2.0, 0.4), truncated(Gamma(2.0, 1.0), 1.0, 9.0),
        censored(Normal(), -1.0, 1.0), 2.0 + 3.0 * Gamma(2.0, 1.0),
        MixtureModel([Normal(0.0, 1.0), Normal(2.0, 1.0)], [0.3, 0.7]),
        Dirac(2.0), Uniform(0.0, 1.0), InverseGamma(2.0, 3.0),
        MixtureModel(
            Union{Gamma{Float64}, LogNormal{Float64}}[
                Gamma(2.0, 1.0), LogNormal(),
            ],
            [0.3, 0.7]
        ),
    )
    for d in laws
        @test map_params(identity, d) == d
    end
    @test map_params(x -> 2x, Gamma(2.0, 1.0)) == Gamma(4.0, 2.0)
    # Integers are not parameters, and checks are skipped.
    @test params(map_params(x -> -x, Binomial(10, 0.3))) == (10, -0.3)

    struct NoParams end
    @test_throws ArgumentError map_params(identity, NoParams())
end
