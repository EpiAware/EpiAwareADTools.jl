# Value-level unit tests for the AD-safe hooks and the tape-strip pair. These
# need no AD backend — they pin that the hooks agree with the stock
# Distributions functions on the primal (non-AD) path and that the strip
# helpers behave as identities on plain values. Backend gradient coverage lives
# in the `:ad` items under `test/ad/`.

@testitem "hooks agree with Distributions on Gamma" begin
    using EpiAwareADTools
    using Distributions: Gamma, cdf, logcdf, ccdf, logccdf, pdf

    d = Gamma(2.3, 1.7)
    for x in (0.4, 1.0, 3.2, 8.0)
        @test cdf_ad_safe(d, x) ≈ cdf(d, x)
        @test logcdf_ad_safe(d, x) ≈ logcdf(d, x)
        @test ccdf_ad_safe(d, x) ≈ ccdf(d, x)
        @test logccdf_ad_safe(d, x) ≈ logccdf(d, x)
        @test pdf_ad_safe(d, x) ≈ pdf(d, x)
    end
end

@testitem "logccdf_ad_safe preserves the Gamma far right tail" begin
    using EpiAwareADTools
    using Distributions: Gamma, logccdf

    # EpiAwareADTools#47: `log1p(-F)` underflows to `-Inf` once `F` rounds to
    # `1` in Float64, far short of where the stock evaluator (which computes
    # the survival directly rather than as `1 - F`) stays finite. Values
    # mirror the issue's own measurements on `main`, where `x = 45` had
    # already gone to `-Inf` and `x = 40` was 0.7% out.
    d = Gamma(2.0, 1.0)
    for x in (0.4, 1.0, 3.2, 8.0, 20.0, 30.0, 40.0, 45.0, 100.0, 1000.0)
        @test logccdf_ad_safe(d, x) ≈ logccdf(d, x) rtol = 1.0e-9
    end
end

@testitem "hooks agree with Distributions on Beta" begin
    using EpiAwareADTools
    using Distributions: Beta, cdf, logcdf, ccdf, logccdf, pdf

    d = Beta(2.3, 1.7)
    for x in (0.05, 0.3, 0.6, 0.95)
        @test cdf_ad_safe(d, x) ≈ cdf(d, x)
        @test logcdf_ad_safe(d, x) ≈ logcdf(d, x)
        @test ccdf_ad_safe(d, x) ≈ ccdf(d, x)
        @test logccdf_ad_safe(d, x) ≈ logccdf(d, x)
        @test pdf_ad_safe(d, x) ≈ pdf(d, x)
    end
end

@testitem "hooks fall through for a distribution with no dedicated method" begin
    using EpiAwareADTools
    using Distributions: Normal, Exponential, cdf, logcdf, ccdf, logccdf, pdf

    for d in (Normal(1.0, 2.0), Exponential(1.5))
        for x in (0.3, 1.5, 4.0)
            @test cdf_ad_safe(d, x) == cdf(d, x)
            @test logcdf_ad_safe(d, x) == logcdf(d, x)
            @test ccdf_ad_safe(d, x) == ccdf(d, x)
            @test logccdf_ad_safe(d, x) == logccdf(d, x)
            @test pdf_ad_safe(d, x) == pdf(d, x)
        end
    end
end

@testitem "hook Gamma boundary guards" begin
    using EpiAwareADTools
    using Distributions: Gamma

    d = Gamma(2.0, 1.5)
    # Non-positive evaluation points: CDF/survival limits.
    @test cdf_ad_safe(d, 0.0) == 0.0
    @test logcdf_ad_safe(d, 0.0) == -Inf
    @test logcdf_ad_safe(d, -1.0) == -Inf
    @test ccdf_ad_safe(d, 0.0) == 1.0
    @test logccdf_ad_safe(d, 0.0) == 0.0
    @test logccdf_ad_safe(d, -1.0) == 0.0
end

@testitem "hook Beta boundary guards" begin
    using EpiAwareADTools
    using Distributions: Beta

    d = Beta(2.0, 1.5)
    # Non-positive evaluation points: CDF/survival limits.
    @test cdf_ad_safe(d, 0.0) == 0.0
    @test logcdf_ad_safe(d, 0.0) == -Inf
    @test logcdf_ad_safe(d, -1.0) == -Inf
    @test ccdf_ad_safe(d, 0.0) == 1.0
    @test logccdf_ad_safe(d, 0.0) == 0.0
    @test logccdf_ad_safe(d, -1.0) == 0.0
    # At-or-above-one evaluation points: CDF saturates to 1.
    @test cdf_ad_safe(d, 1.0) == 1.0
    @test ccdf_ad_safe(d, 1.0) == 0.0
end

@testitem "hooks agree with Distributions on TDist" begin
    using EpiAwareADTools
    using Distributions: TDist, cdf, logcdf, ccdf, logccdf, pdf

    for ν in (0.5, 2.5, 5.0, 30.0)
        d = TDist(ν)
        for x in (-4.0, -1.0, -0.25, 0.0, 0.25, 1.0, 4.0)
            @test cdf_ad_safe(d, x) ≈ cdf(d, x)
            @test logcdf_ad_safe(d, x) ≈ logcdf(d, x)
            @test ccdf_ad_safe(d, x) ≈ ccdf(d, x)
            @test logccdf_ad_safe(d, x) ≈ logccdf(d, x)
            @test pdf_ad_safe(d, x) ≈ pdf(d, x)
        end
    end
end

@testitem "hooks agree with Distributions on a location-scale TDist" begin
    using EpiAwareADTools
    using Distributions: TDist, cdf, logcdf, ccdf, logccdf

    # `μ + σ * TDist(ν)` is the wrapper an affine reparameterisation builds.
    # A negative scale flips the CDF and survival, which the hooks follow the
    # stock evaluator in handling.
    for d in (0.3 + 1.4 * TDist(5.0), 0.3 + (-1.4) * TDist(5.0))
        for x in (-4.0, -1.0, 0.3, 1.0, 4.0)
            @test cdf_ad_safe(d, x) ≈ cdf(d, x)
            @test logcdf_ad_safe(d, x) ≈ logcdf(d, x)
            @test ccdf_ad_safe(d, x) ≈ ccdf(d, x)
            @test logccdf_ad_safe(d, x) ≈ logccdf(d, x)
        end
    end
end

@testitem "logcdf_ad_safe preserves the Student-t far tail" begin
    using EpiAwareADTools
    using SpecialFunctions: logbeta
    using Distributions: TDist

    # The small tail is computed directly rather than as `1 - F`. Ground
    # truth is the leading term of the incomplete beta as its argument goes to
    # zero, `I_u(p, q) → u^p / (p B(p, q))`, which is independent of both this
    # implementation and Distributions.jl; the stock evaluator reaches the
    # same tail through the complementary branch and has lost most of its
    # significant digits by `x = -1e8`.
    asymptote(ν, x) = (ν / 2) * log(ν / x^2) - log(ν) - logbeta(ν / 2, 0.5)

    for ν in (1.5, 5.0, 12.0), x in (1.0e4, 1.0e6, 1.0e8)
        @test logcdf_ad_safe(TDist(ν), -x) ≈ asymptote(ν, x) rtol = 1.0e-8
        @test logccdf_ad_safe(TDist(ν), x) ≈ asymptote(ν, x) rtol = 1.0e-8
    end
end

@testitem "hooks agree with Distributions on LogNormal" begin
    using EpiAwareADTools
    using Distributions: LogNormal, cdf, logcdf, ccdf, logccdf, pdf

    d = LogNormal(1.0, 0.75)
    for x in (0.3, 1.2, 2.5, 5.1)
        @test cdf_ad_safe(d, x) ≈ cdf(d, x)
        @test logcdf_ad_safe(d, x) ≈ logcdf(d, x)
        @test ccdf_ad_safe(d, x) ≈ ccdf(d, x)
        @test logccdf_ad_safe(d, x) ≈ logccdf(d, x)
        @test pdf_ad_safe(d, x) ≈ pdf(d, x)
    end
end

@testitem "hooks agree with Distributions on Weibull" begin
    using EpiAwareADTools
    using Distributions: Weibull, cdf, logcdf, ccdf, logccdf, pdf

    d = Weibull(2.0, 1.5)
    for x in (0.3, 1.2, 2.5, 5.1)
        @test cdf_ad_safe(d, x) ≈ cdf(d, x)
        @test logcdf_ad_safe(d, x) ≈ logcdf(d, x)
        @test ccdf_ad_safe(d, x) ≈ ccdf(d, x)
        @test logccdf_ad_safe(d, x) ≈ logccdf(d, x)
        @test pdf_ad_safe(d, x) ≈ pdf(d, x)
    end
end

@testitem "hook LogNormal boundary guards" begin
    using EpiAwareADTools
    using Distributions: LogNormal

    d = LogNormal(1.0, 0.75)
    # Non-positive evaluation points: CDF/survival limits.
    @test cdf_ad_safe(d, 0.0) == 0.0
    @test cdf_ad_safe(d, -1.0) == 0.0
    @test logcdf_ad_safe(d, 0.0) == -Inf
    @test logcdf_ad_safe(d, -1.0) == -Inf
    @test ccdf_ad_safe(d, 0.0) == 1.0
    @test ccdf_ad_safe(d, -1.0) == 1.0
    @test logccdf_ad_safe(d, 0.0) == 0.0
    @test logccdf_ad_safe(d, -1.0) == 0.0
    @test pdf_ad_safe(d, 0.0) == 0.0
    @test pdf_ad_safe(d, -1.0) == 0.0
end

@testitem "hook Weibull boundary guards" begin
    using EpiAwareADTools
    using Distributions: Weibull

    d = Weibull(2.0, 1.5)
    # Non-positive evaluation points: only `logcdf_ad_safe` needs a
    # dedicated guard here (the stock `cdf`/`ccdf`/`logccdf`/`pdf` already
    # have a finite gradient at the boundary), but all five values are
    # pinned so a future change cannot silently reintroduce the NaN on one
    # of them.
    @test cdf_ad_safe(d, 0.0) == 0.0
    @test cdf_ad_safe(d, -1.0) == 0.0
    @test logcdf_ad_safe(d, 0.0) == -Inf
    @test logcdf_ad_safe(d, -1.0) == -Inf
    @test ccdf_ad_safe(d, 0.0) == 1.0
    @test ccdf_ad_safe(d, -1.0) == 1.0
    @test logccdf_ad_safe(d, 0.0) == 0.0
    @test logccdf_ad_safe(d, -1.0) == 0.0
    @test pdf_ad_safe(d, 0.0) == 0.0
    @test pdf_ad_safe(d, -1.0) == 0.0
end

@testitem "primal is the identity on plain reals" begin
    using EpiAwareADTools: primal

    @test primal(3.0) === 3.0
    @test primal(2.0f0) === 2.0f0
    @test primal(4) === 4
end

@testitem "primal strips (nested) tuples elementwise" begin
    using EpiAwareADTools: primal

    # A composite distribution's `params` returns nested per-component
    # tuples, so the Tuple method must recurse.
    @test primal(((1.0, 2.0), 3.0)) === ((1.0, 2.0), 3.0)
    @test primal(()) === ()
end

@testitem "primal strips a Dual inside a tuple" begin
    using ForwardDiff: Dual
    using EpiAwareADTools: primal

    stripped = primal((Dual{:t}(2.0, 1.0), 3.0))
    @test stripped === (2.0, 3.0)
end

@testitem "primal_distribution rebuilds from primal params" begin
    using EpiAwareADTools: primal_distribution
    using Distributions: Gamma, Beta, Normal, LogNormal, params

    for d in (
            Gamma(2.0, 1.5), Beta(2.0, 1.5), Normal(-0.5, 0.8),
            LogNormal(0.2, 0.3),
        )
        p = primal_distribution(d)
        @test p == d
        @test params(p) == params(d)
    end
end

@testitem "hooks accept a leaf that is not a UnivariateDistribution" begin
    using EpiAwareADTools
    using Distributions

    # A leaf that implements the univariate interface through the
    # Distributions.jl generic functions without subtyping
    # `UnivariateDistribution`.
    struct DuckExponential{T <: Real}
        θ::T
    end
    Distributions.cdf(d::DuckExponential, x::Real) = cdf(Exponential(d.θ), x)
    Distributions.ccdf(d::DuckExponential, x::Real) = ccdf(Exponential(d.θ), x)
    Distributions.pdf(d::DuckExponential, x::Real) = pdf(Exponential(d.θ), x)
    function Distributions.logcdf(d::DuckExponential, x::Real)
        return logcdf(Exponential(d.θ), x)
    end
    function Distributions.logccdf(d::DuckExponential, x::Real)
        return logccdf(Exponential(d.θ), x)
    end

    d = DuckExponential(1.5)
    ref = Exponential(1.5)
    @test !(d isa UnivariateDistribution)
    for x in (0.3, 1.5, 4.0)
        @test cdf_ad_safe(d, x) == cdf(ref, x)
        @test logcdf_ad_safe(d, x) == logcdf(ref, x)
        @test ccdf_ad_safe(d, x) == ccdf(ref, x)
        @test logccdf_ad_safe(d, x) == logccdf(ref, x)
        @test pdf_ad_safe(d, x) == pdf(ref, x)
    end
end

@testitem "hooks agree with Distributions on Skellam" begin
    using EpiAwareADTools
    using Distributions: Skellam, cdf, logcdf, ccdf, logccdf

    for d in (
            Skellam(2.3, 1.7),
            Skellam(0.2, 5.1),
            Skellam(1.0e-8, 1.0),
            Skellam(2.3f0, 1.7f0),
        )
        for x in (-10, -1, -0.3, 0, 0.7, 1, 5, 5.9)
            d64 = Skellam(Float64(d.μ1), Float64(d.μ2))
            k = floor(Int, x)
            @test cdf_ad_safe(d, x) ≈ cdf(d, x) rtol = 1.0e-6
            if cdf(d64, k) < 1.0 - 1.0e-12
                @test Float64(logcdf_ad_safe(d, x)) ≈ logcdf(d64, x) rtol = 1.0e-6
            else
                @test isfinite(logcdf_ad_safe(d, x)) && logcdf_ad_safe(d, x) < 0
            end
            ref_ccdf = k < 0 ? ccdf(d64, x) : cdf(Skellam(d64.μ2, d64.μ1), -k - 1)
            @test Float64(ccdf_ad_safe(d, x)) ≈ ref_ccdf rtol = 1.0e-6
            @test Float64(logccdf_ad_safe(d, x)) ≈ log(ref_ccdf) rtol = 1.0e-6
        end
    end
end

@testitem "Skellam boundary guards and Float32 preservation" begin
    using EpiAwareADTools
    using Distributions: Skellam

    d = Skellam(2.3, 1.7)
    @test cdf_ad_safe(d, -Inf) == 0.0
    @test cdf_ad_safe(d, Inf) == 1.0
    @test isnan(cdf_ad_safe(d, NaN))
    @test logcdf_ad_safe(d, -Inf) == -Inf
    @test logcdf_ad_safe(d, Inf) == 0.0
    @test isnan(logcdf_ad_safe(d, NaN))
    @test ccdf_ad_safe(d, -Inf) == 1.0
    @test ccdf_ad_safe(d, Inf) == 0.0
    @test isnan(ccdf_ad_safe(d, NaN))
    @test logccdf_ad_safe(d, -Inf) == 0.0
    @test logccdf_ad_safe(d, Inf) == -Inf
    @test isnan(logccdf_ad_safe(d, NaN))

    d32 = Skellam(2.3f0, 1.7f0)
    @test cdf_ad_safe(d32, 1) isa Float32
    @test logcdf_ad_safe(d32, 1) isa Float32
    @test ccdf_ad_safe(d32, 1) isa Float32
    @test logccdf_ad_safe(d32, 1) isa Float32

    # Right tail stays positive and finite where `1 - cdf` underflows to 0.
    @test ccdf_ad_safe(d, 25) > 0.0
    @test isfinite(logccdf_ad_safe(d, 25))
end

@testitem "hooks agree with Distributions on derived Gamma and Beta families" begin
    using EpiAwareADTools
    using Distributions: Erlang, InverseGamma, Chi, Chisq, BetaPrime, FDist,
        Gamma, Beta, Normal, Binomial, AffineDistribution, MixtureModel,
        cdf, logcdf, ccdf, logccdf, pdf

    families = (
        ("Erlang", Erlang(3, 1.5), (0.5, 2.0, 6.0)),
        ("InverseGamma", InverseGamma(3.5, 2.0), (0.3, 1.2, 4.0)),
        ("Chi", Chi(4.0), (0.4, 1.5, 3.5)),
        ("Chisq", Chisq(4.0), (0.5, 2.5, 8.0)),
        ("BetaPrime", BetaPrime(2.0, 3.0), (0.2, 1.0, 5.0)),
        ("FDist", FDist(4.0, 6.0), (0.2, 1.0, 5.0)),
        (
            "AffineGammaPos",
            AffineDistribution(0.5, 1.5, Gamma(2.3, 1.2)),
            (1.0, 3.0, 7.0),
        ),
        (
            "AffineGammaNeg",
            AffineDistribution(2.0, -1.5, Gamma(2.3, 1.2)),
            (-5.0, -1.0, 1.5),
        ),
        (
            "AffineBinomPos",
            AffineDistribution(1.0, 2.0, Binomial(5, 0.4)),
            (0.0, 3.0, 7.0),
        ),
        (
            "AffineBinomNeg",
            AffineDistribution(1.0, -2.0, Binomial(5, 0.4)),
            (-9.0, -3.0, 0.5),
        ),
        (
            "MixtureModel",
            MixtureModel([Gamma(2.0, 1.0), Beta(2.0, 3.0)], [0.4, 0.6]),
            (0.2, 0.8, 3.0),
        ),
    )

    for (name, d, xs) in families
        for x in xs
            @test isapprox(cdf_ad_safe(d, x), cdf(d, x); rtol = 1.0e-12)
            @test isapprox(logcdf_ad_safe(d, x), logcdf(d, x); rtol = 1.0e-12)
            @test isapprox(ccdf_ad_safe(d, x), ccdf(d, x); rtol = 1.0e-12)
            @test isapprox(logccdf_ad_safe(d, x), logccdf(d, x); rtol = 1.0e-12)
            @test isapprox(pdf_ad_safe(d, x), pdf(d, x); rtol = 1.0e-12)
        end
    end

    # Boundary guards on positive-support families (including InverseGamma x <= 0
    # where Distributions.pdf throws DomainError).
    for d in (
            Erlang(3, 1.5), InverseGamma(3.5, 2.0), Chi(4.0), Chisq(4.0),
            BetaPrime(2.0, 3.0), FDist(4.0, 6.0),
        )
        for x in (-0.5, 0.0)
            @test cdf_ad_safe(d, x) === 0.0
            @test logcdf_ad_safe(d, x) === -Inf
            @test ccdf_ad_safe(d, x) === 1.0
            @test logccdf_ad_safe(d, x) === 0.0
            @test pdf_ad_safe(d, x) === 0.0
        end
    end

    # +Inf boundary on BetaPrime and FDist.
    for d in (BetaPrime(2.0, 3.0), FDist(4.0, 6.0))
        @test cdf_ad_safe(d, Inf) === 1.0
        @test logcdf_ad_safe(d, Inf) === 0.0
        @test ccdf_ad_safe(d, Inf) === 0.0
        @test logccdf_ad_safe(d, Inf) === -Inf
    end

    # Far right tail on BetaPrime and FDist preserves accuracy.
    for d in (BetaPrime(2.0, 3.0), FDist(4.0, 6.0))
        @test logccdf_ad_safe(d, 1.0e6) ≈ logccdf(d, 1.0e6) rtol = 1.0e-9
    end

    # Degenerate Erlang(0, theta) point mass at 0.
    d0 = Erlang(0, 1.5)
    @test cdf_ad_safe(d0, -0.5) === 0.0
    @test cdf_ad_safe(d0, 0.0) === 1.0
    @test ccdf_ad_safe(d0, 1.0) === 0.0
    @test logccdf_ad_safe(d0, 1.0) === -Inf
end

@testitem "quantile_ad_safe matches Distributions in bulk, tails, and bounds" begin
    using EpiAwareADTools
    using Distributions: Normal, LogNormal, Exponential, Weibull, Gamma, Beta,
        Erlang, InverseGamma, Chi, Chisq, BetaPrime, FDist, TDist,
        AffineDistribution, MixtureModel, quantile, cquantile, minimum, maximum

    dists = (
        Normal(1.0, 2.0),
        LogNormal(0.5, 0.6),
        Exponential(1.5),
        Weibull(2.0, 1.5),
        Gamma(2.5, 1.5),
        Beta(2.0, 3.0),
        Erlang(3, 1.5),
        InverseGamma(3.5, 2.0),
        Chi(4.0),
        Chisq(4.0),
        BetaPrime(2.0, 3.0),
        FDist(4.0, 6.0),
        TDist(5.0),
        AffineDistribution(0.5, 1.5, Gamma(2.5, 1.5)),
        AffineDistribution(0.5, -1.5, Gamma(2.5, 1.5)),
        MixtureModel([Gamma(2.0, 1.0), Beta(2.0, 3.0)], [0.4, 0.6]),
    )

    for d in dists
        @test quantile_ad_safe(d, 0.0) == minimum(d)
        @test quantile_ad_safe(d, 1.0) == maximum(d)
        @test isapprox(quantile_ad_safe(d, 0.4), quantile(d, 0.4); rtol = 1.0e-11)
        @test isapprox(
            quantile_ad_safe(d, 1.0e-12), quantile(d, 1.0e-12); rtol = 1.0e-9
        )
        # Note: `Distributions.cquantile(MixtureModel, 1e-12)` bisects `cdf`,
        # which loses ~8 digits near `1 - 1e-12`, whereas `quantile_ad_safe`
        # refines in `logccdf` space; assert the exact tail residual alongside
        # the looser comparison to `cquantile`.
        q_hi = quantile_ad_safe(d, 1.0 - 1.0e-12)
        @test isapprox(
            logccdf_ad_safe(d, q_hi), log1p(-(1.0 - 1.0e-12)); atol = 1.0e-11
        )
        @test isapprox(
            q_hi, cquantile(d, 1.0 - (1.0 - 1.0e-12));
            rtol = d isa MixtureModel ? 1.0e-6 : 1.0e-9
        )
    end

    @test_throws DomainError quantile_ad_safe(Gamma(2.0, 1.0), -0.1)
    @test_throws DomainError quantile_ad_safe(Gamma(2.0, 1.0), 1.1)
end
