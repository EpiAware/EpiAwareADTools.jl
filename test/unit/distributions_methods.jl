@testitem "ForwardDiff extension adds exactly the documented Distributions methods" begin
    using EpiAwareADTools, Distributions, ForwardDiff, Test

    ext = Base.get_extension(EpiAwareADTools, :EpiAwareADToolsForwardDiffExt)
    @test ext isa Module
    families = (
        Gamma, Beta, TDist, Erlang, InverseGamma, Chi, Chisq, BetaPrime, FDist,
    )
    for f in (Distributions.logcdf, Distributions.logccdf)
        added = filter(m -> m.module === ext, collect(methods(f)))
        # Three signatures per family, as listed in
        # docs/src/extensions/distributions-methods.md.
        @test length(added) == 3 * length(families)
    end

    # The plain-float path stays on `Distributions`' own methods.
    for D in families
        d = if D in (Chi, Chisq, TDist)
            D(3.0)
        elseif D in (FDist, Beta, BetaPrime, Gamma, InverseGamma)
            D(3.0, 4.0)
        else
            D(3, 1.5)  # Erlang takes an integer shape
        end
        for f in (Distributions.logcdf, Distributions.logccdf)
            @test which(f, Tuple{typeof(d), Float64}).module !== ext
        end
    end
end

@testitem "SurvivalDistributions extension adds exactly one Distributions method" begin
    using EpiAwareADTools, Distributions, SurvivalDistributions, Test

    ext = Base.get_extension(
        EpiAwareADTools, :EpiAwareADToolsSurvivalDistributionsExt
    )
    @test ext isa Module
    added = filter(
        m -> m.module === ext, collect(methods(Distributions.logcdf))
    )
    @test length(added) == 1
    # `cdf`, `ccdf` and `logccdf` are owned upstream and are not redefined here.
    for f in (Distributions.cdf, Distributions.ccdf, Distributions.logccdf)
        @test isempty(filter(m -> m.module === ext, collect(methods(f))))
    end
end

@testitem "logpdf_ad_safe is public and falls through to logpdf" begin
    using EpiAwareADTools, Distributions, Test

    @test Base.isexported(EpiAwareADTools, :logpdf_ad_safe)
    d = Normal(1.0, 2.0)
    @test logpdf_ad_safe(d, 0.3) == logpdf(d, 0.3)
    g = Gamma(2.0, 1.5)
    @test logpdf_ad_safe(g, 3.0) ≈ logpdf(g, 3.0)
    @test logpdf_ad_safe(g, -1.0) == -Inf
    @test logpdf_ad_safe(Beta(2.0, 3.0), 0.4) ≈ logpdf(Beta(2.0, 3.0), 0.4)
    @test @inferred(logpdf_ad_safe(g, 3.0)) isa Float64
end

@testitem "density hooks return the limit at the edge of the support" begin
    using EpiAwareADTools, Distributions, ForwardDiff

    # (law at θ, θ, edge, log density there, its gradient in θ and the point)
    finite = (
        (θ -> Gamma(θ[1], θ[2]), [1.0, 2.0], 0.0, -log(2), [0, -0.5, -0.5]),
        (θ -> Weibull(θ[1], θ[2]), [1.0, 2.0], 0.0, -log(2), [0, -0.5, -0.5]),
        (θ -> Erlang(1, θ[1]), [2.0], 0.0, -log(2), [-0.5, -0.5]),
        (θ -> Chisq(θ[1]), [2.0], 0.0, -log(2), [0, -0.5]),
        (θ -> Chi(θ[1]), [1.0], 0.0, log(2 / π) / 2, [0, 0]),
        (θ -> BetaPrime(θ[1], θ[2]), [1.0, 3.0], 0.0, log(3), [0, 1 / 3, -4]),
        (θ -> FDist(θ[1], θ[2]), [2.0, 5.0], 0.0, 0.0, [0, 0, -1.4]),
        (θ -> Beta(θ[1], θ[2]), [1.0, 3.0], 0.0, log(3), [0, 1 / 3, -2]),
        (θ -> Beta(θ[1], θ[2]), [3.0, 1.0], 1.0, log(3), [1 / 3, 0, 2]),
    )
    for (law, θ, edge, value, gradient) in finite
        @test logpdf_ad_safe(law(θ), edge) ≈ value atol = 1.0e-12
        @test pdf_ad_safe(law(θ), edge) ≈ exp(value)
        f = v -> logpdf_ad_safe(law(v[1:(end - 1)]), v[end])
        @test ForwardDiff.gradient(f, [θ; edge]) ≈ gradient atol = 1.0e-12
    end

    infinite = (
        (Gamma(0.5, 2.0), 0.0, Inf), (Gamma(2.5, 2.0), 0.0, -Inf),
        (Weibull(0.5, 2.0), 0.0, Inf), (Chisq(1.0), 0.0, Inf),
        (Chi(0.5), 0.0, Inf), (BetaPrime(0.5, 3.0), 0.0, Inf),
        (FDist(1.0, 5.0), 0.0, Inf), (Beta(0.5, 3.0), 0.0, Inf),
        (Beta(3.0, 0.5), 1.0, Inf), (LogNormal(0.0, 1.0), 0.0, -Inf),
        (InverseGamma(2.0, 1.0), 0.0, -Inf),
        (MixtureModel([Gamma(0.5, 2.0), Gamma(2.0, 1.0)]), 0.0, Inf),
    )
    for (law, edge, value) in infinite
        @test logpdf_ad_safe(law, edge) == value
        @test pdf_ad_safe(law, edge) == exp(value)
    end
end

@testitem "density hooks of a truncated law match Distributions" begin
    using EpiAwareADTools, Distributions

    laws = (
        truncated(Gamma(1.5, 1.2), 0.5, 4.0),
        truncated(Normal(); lower = 0),
        truncated(Poisson(3.0), 1, 5),
    )
    for d in laws, x in (-1.0, 0.0, 0.5, 2.0, 4.0, 5.0, 9.0)
        @test logpdf_ad_safe(d, x) ≈ logpdf(d, x)
        @test pdf_ad_safe(d, x) ≈ pdf(d, x)
    end
end
