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
