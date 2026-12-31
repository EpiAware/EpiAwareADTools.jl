# Unit-level AD coverage for derived incomplete-Gamma/Beta families,
# AffineDistribution, MixtureModel, and second-order `quantile_ad_safe`.
# End-to-end 7-backend gradient matrix coverage lives in `ADFixtures`.

@testitem "quantile_ad_safe ForwardDiff gradient and Hessian match finite differences" tags = [
    :ad, :forwarddiff,
] begin
    using Distributions: Normal, LogNormal, Exponential, Weibull, Gamma, Beta,
        Erlang, InverseGamma, Chi, Chisq, BetaPrime, FDist, TDist,
        AffineDistribution, MixtureModel, quantile
    using FiniteDifferences: FiniteDifferences, central_fdm
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: quantile_ad_safe

    fdm = central_fdm(5, 1)

    # Scalar + distribution parameter gradients across bulk and deep tails.
    cases = (
        (
            "Gamma", θ -> quantile_ad_safe(Gamma(θ[1], θ[2]), θ[3]),
            [2.5, 1.5, 0.4],
        ),
        (
            "Beta", θ -> quantile_ad_safe(Beta(θ[1], θ[2]), θ[3]),
            [2.0, 3.0, 0.4],
        ),
        ("Erlang", θ -> quantile_ad_safe(Erlang(3, θ[1]), θ[2]), [1.5, 0.4]),
        (
            "InverseGamma",
            θ -> quantile_ad_safe(InverseGamma(θ[1], θ[2]), θ[3]),
            [3.5, 2.0, 0.4],
        ),
        ("Chi", θ -> quantile_ad_safe(Chi(θ[1]), θ[2]), [4.0, 0.4]),
        ("Chisq", θ -> quantile_ad_safe(Chisq(θ[1]), θ[2]), [4.0, 0.4]),
        (
            "BetaPrime",
            θ -> quantile_ad_safe(BetaPrime(θ[1], θ[2]), θ[3]),
            [2.0, 3.0, 0.4],
        ),
        (
            "FDist", θ -> quantile_ad_safe(FDist(θ[1], θ[2]), θ[3]),
            [4.0, 6.0, 0.4],
        ),
        ("TDist", θ -> quantile_ad_safe(TDist(θ[1]), θ[2]), [5.0, 0.2]),
        (
            "AffineDistribution pos",
            θ -> quantile_ad_safe(
                AffineDistribution(θ[1], θ[2], Gamma(θ[3], θ[4])), θ[5]
            ),
            [0.5, 1.5, 2.5, 1.2, 0.4],
        ),
        (
            "AffineDistribution neg",
            θ -> quantile_ad_safe(
                AffineDistribution(θ[1], θ[2], Gamma(θ[3], θ[4])), θ[5]
            ),
            [0.5, -1.5, 2.5, 1.2, 0.4],
        ),
        (
            "MixtureModel",
            θ -> quantile_ad_safe(
                MixtureModel(
                    [Gamma(θ[1], θ[2]), Beta(θ[3], 2.0)], [θ[4], 1 - θ[4]]
                ),
                θ[5],
            ),
            [2.0, 1.2, 2.5, 0.4, 0.55],
        ),
    )

    for (name, f, θ₀) in cases
        g = ForwardDiff.gradient(f, θ₀)
        ref = first(FiniteDifferences.grad(fdm, f, θ₀))
        @test isapprox(g, ref; rtol = 1.0e-7, atol = 1.0e-9)
    end

    # Second-order ForwardDiff.hessian accuracy in bulk AND deep tails
    # (p = 1e-12 and p = 1 - 1e-12).
    hess_cases = (
        (
            "Gamma bulk", θ -> quantile_ad_safe(Gamma(θ[1], θ[2]), 0.4),
            [2.5, 1.5],
        ),
        (
            "Gamma left tail",
            θ -> quantile_ad_safe(Gamma(θ[1], θ[2]), 1.0e-12),
            [2.5, 1.5],
        ),
        (
            "Gamma right tail",
            θ -> quantile_ad_safe(Gamma(θ[1], θ[2]), 1.0 - 1.0e-12),
            [2.5, 1.5],
        ),
        (
            "Beta bulk", θ -> quantile_ad_safe(Beta(θ[1], θ[2]), 0.4),
            [2.0, 3.0],
        ),
        (
            "Beta left tail",
            θ -> quantile_ad_safe(Beta(θ[1], θ[2]), 1.0e-12),
            [2.0, 3.0],
        ),
        (
            "Beta right tail",
            θ -> quantile_ad_safe(Beta(θ[1], θ[2]), 1.0 - 1.0e-12),
            [2.0, 3.0],
        ),
        (
            "TDist left tail", θ -> quantile_ad_safe(TDist(θ[1]), 1.0e-12),
            [5.0],
        ),
        (
            "InverseGamma right tail",
            θ -> quantile_ad_safe(InverseGamma(θ[1], θ[2]), 1.0 - 1.0e-12),
            [3.5, 2.0],
        ),
    )

    for (name, f, θ₀) in hess_cases
        H_ad = ForwardDiff.hessian(f, θ₀)
        H_ref = reduce(
            vcat,
            [
                transpose(
                    first(
                        FiniteDifferences.grad(
                            fdm, t -> ForwardDiff.gradient(f, t)[i], θ₀
                        )
                    )
                ) for i in eachindex(θ₀)
            ],
        )
        @test isapprox(H_ad, H_ref; rtol = 1.0e-6, atol = 1.0e-10)
    end
end

@testitem "truncated derived Gamma/Beta families differentiate under ForwardDiff" tags = [
    :ad, :forwarddiff,
] begin
    using Distributions: Erlang, InverseGamma, Chi, Chisq, BetaPrime, FDist,
        truncated, logpdf
    using FiniteDifferences: FiniteDifferences, central_fdm
    using ForwardDiff: ForwardDiff
    using EpiAwareADTools: cdf_ad_safe, pdf_ad_safe

    fdm = central_fdm(5, 1)

    for (f, θ₀) in (
            (θ -> logpdf(truncated(Erlang(3, θ[1]), 0.5, 8.0), 2.0), [1.5]),
            (
                θ -> logpdf(
                    truncated(InverseGamma(θ[1], θ[2]), 0.3, 6.0), 1.5
                ),
                [3.5, 2.0],
            ),
            (θ -> logpdf(truncated(Chi(θ[1]), 0.5, 5.0), 2.0), [4.0]),
            (θ -> logpdf(truncated(Chisq(θ[1]), 0.5, 10.0), 2.5), [4.0]),
            (
                θ -> logpdf(truncated(BetaPrime(θ[1], θ[2]), 0.2, 5.0), 1.2),
                [2.0, 3.0],
            ),
            (
                θ -> logpdf(truncated(FDist(θ[1], θ[2]), 0.2, 5.0), 1.2),
                [4.0, 6.0],
            ),
        )
        g = ForwardDiff.gradient(f, θ₀)
        ref = first(FiniteDifferences.grad(fdm, f, θ₀))
        @test isapprox(g, ref; rtol = 1.0e-7, atol = 1.0e-9)
    end

    # Type-stable zero gradient at the non-positive support boundary
    # (including Float32).
    for (mk, θ₀) in (
            (θ -> Erlang(3, θ[1]), [1.5]),
            (θ -> InverseGamma(θ[1], θ[2]), [3.5, 2.0]),
            (θ -> Chi(θ[1]), [4.0]),
            (θ -> Chisq(θ[1]), [4.0]),
            (θ -> BetaPrime(θ[1], θ[2]), [2.0, 3.0]),
            (θ -> FDist(θ[1], θ[2]), [4.0, 6.0]),
        )
        @test ForwardDiff.gradient(θ -> pdf_ad_safe(mk(θ), 0.0), θ₀) ==
            zeros(length(θ₀))
        @test ForwardDiff.gradient(θ -> pdf_ad_safe(mk(θ), -0.5), θ₀) ==
            zeros(length(θ₀))
    end

    # Float32 stays Float32 on boundary guards without widening.
    for d in (
            Erlang(3, 1.5f0), InverseGamma(3.5f0, 2.0f0), Chi(4.0f0),
            Chisq(4.0f0), BetaPrime(2.0f0, 3.0f0), FDist(4.0f0, 6.0f0),
        )
        @test pdf_ad_safe(d, 0.0f0) isa Float32
        @test cdf_ad_safe(d, 0.0f0) isa Float32
    end
end
