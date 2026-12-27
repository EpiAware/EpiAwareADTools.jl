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

    # `log1p(-F)` underflows to `-Inf` once `F` rounds to `1` in Float64,
    # far short of where the stock evaluator (which computes the survival
    # directly rather than as `1 - F`) stays finite. A `1 - F` form gives
    # `-Inf` at `x = 45` and is 0.7% out at `x = 40`.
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
                @test Float64(logcdf_ad_safe(d, x)) ≈
                    logcdf(d64, x) rtol = 1.0e-6
            else
                @test isfinite(logcdf_ad_safe(d, x)) && logcdf_ad_safe(d, x) < 0
            end
            ref_ccdf = k < 0 ? ccdf(d64, x) :
                cdf(Skellam(d64.μ2, d64.μ1), -k - 1)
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

    # Boundary guards on positive-support families (including InverseGamma
    # x <= 0 where Distributions.pdf throws DomainError).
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
        @test isapprox(
            quantile_ad_safe(d, 0.4), quantile(d, 0.4); rtol = 1.0e-11
        )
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
            rtol = d isa MixtureModel ? 1.0e-5 : 1.0e-9
        )
    end

    @test_throws DomainError quantile_ad_safe(Gamma(2.0, 1.0), -0.1)
    @test_throws DomainError quantile_ad_safe(Gamma(2.0, 1.0), 1.1)
end

@testitem "Skellam pdf_ad_safe and logpdf_ad_safe handle integer, non-integer, and AD inputs" begin
    using EpiAwareADTools
    using Distributions: Skellam, pdf, logpdf
    using ForwardDiff: Dual, gradient, derivative, value

    d = Skellam(3.0, 1.5)
    @test pdf_ad_safe(d, 2) ≈ pdf(d, 2)
    @test pdf_ad_safe(d, 2.0) ≈ pdf(d, 2)
    @test pdf_ad_safe(d, 1.5) === 0.0
    @test pdf_ad_safe(d, -Inf) === 0.0
    @test pdf_ad_safe(d, Inf) === 0.0
    @test isnan(pdf_ad_safe(d, NaN))
    @test logpdf_ad_safe(d, 2.0) ≈ logpdf(d, 2)
    @test logpdf_ad_safe(d, 1.5) === -Inf
    @test isnan(logpdf_ad_safe(d, NaN))

    d32 = Skellam(3.0f0, 1.5f0)
    @test pdf_ad_safe(d32, 2.0f0) isa Float32
    @test pdf_ad_safe(d32, 1.5f0) === 0.0f0
    @test logpdf_ad_safe(d32, 1.5f0) === -Inf32

    # Active Skellam parameters with non-integer t and Dual t must not yield
    # NaN partials.
    g_half = gradient(θ -> pdf_ad_safe(Skellam(θ[1], θ[2]), 1.5), [3.0, 1.5])
    @test g_half == [0.0, 0.0]
    g_log_half = gradient(
        θ -> logpdf_ad_safe(Skellam(θ[1], θ[2]), 1.5), [3.0, 1.5]
    )
    @test g_log_half == [0.0, 0.0]
    @test derivative(t -> pdf_ad_safe(Skellam(3.0, 1.5), t), 2.0) === 0.0
    g_both = gradient(
        θ -> pdf_ad_safe(Skellam(θ[1], θ[2]), θ[3]), [3.0, 1.5, 2.0]
    )
    @test all(isfinite, g_both)
    @test iszero(g_both[3])
    @test g_both[1:2] ≈
        gradient(θ -> pdf(Skellam(θ[1], θ[2]), 2), [3.0, 1.5])
end

@testitem "DiscreteAffineDistribution freezes z on active μ and σ without index derivatives" begin
    using EpiAwareADTools
    using Distributions: AffineDistribution, DiscreteNonParametric, Binomial,
        Skellam, cdf, logcdf, ccdf, logccdf
    using ForwardDiff: ForwardDiff, gradient

    # 1. DiscreteNonParametric: Distributions.pdf returns 0.0 for Dual support
    # points.
    probs = [0.2, 0.5, 0.3]
    for σ_sign in (1.0, -1.0)
        θ0 = [0.5, σ_sign * 2.0, probs[1], probs[2]]
        # z = 1.0 is an interior support point with finite logcdf and logccdf.
        u = 0.5 + σ_sign * 2.0 * 1.0
        for (hook, ref_fn) in (
                (cdf_ad_safe, cdf),
                (logcdf_ad_safe, logcdf),
                (ccdf_ad_safe, ccdf),
                (logccdf_ad_safe, logccdf),
            )
            f = θ -> hook(
                AffineDistribution(
                    θ[1], θ[2],
                    DiscreteNonParametric(
                        [0, 1, 2], [θ[3], θ[4], 1 - θ[3] - θ[4]]
                    )
                ),
                u,
            )
            ref = ref_fn(
                AffineDistribution(
                    0.5, σ_sign * 2.0, DiscreteNonParametric([0, 1, 2], probs)
                ),
                u,
            )
            val = f(ForwardDiff.Dual.(θ0, 0.0))
            @test ForwardDiff.value(val) ≈ ref rtol = 1.0e-12
            g = gradient(f, θ0)
            @test iszero(g[1])
            @test iszero(g[2])
            g_inner = gradient(
                p -> ref_fn(
                    AffineDistribution(
                        0.5, σ_sign * 2.0,
                        DiscreteNonParametric(
                            [0, 1, 2], [p[1], p[2], 1 - p[1] - p[2]]
                        )
                    ),
                    u,
                ),
                [probs[1], probs[2]],
            )
            @test g[3:4] ≈ g_inner rtol = 1.0e-12
        end
    end

    # 2. Binomial: must not leak betalogpdf index derivative into μ / σ.
    for σ0 in (1.5, -1.5)
        θb = [0.5, σ0]
        u = 0.5 + σ0 * 2.0 # exact integer z = 2.0
        for (hook, ref_fn) in (
                (cdf_ad_safe, cdf),
                (logcdf_ad_safe, logcdf),
                (ccdf_ad_safe, ccdf),
                (logccdf_ad_safe, logccdf),
            )
            f = θ -> hook(
                AffineDistribution(θ[1], θ[2], Binomial(5, 0.3)), u
            )
            val = f(ForwardDiff.Dual.(θb, 0.0))
            ref = ref_fn(AffineDistribution(0.5, σ0, Binomial(5, 0.3)), u)
            @test ForwardDiff.value(val) ≈ ref rtol = 1.0e-12
            g = gradient(f, θb)
            @test iszero(g[1])
            @test iszero(g[2])
        end
    end

    # 3. Skellam: integer and half-integer z must not produce NaN partials.
    for σ0 in (1.5, -1.5), z_val in (2.0, 1.5)
        θs = [0.5, σ0, 3.0, 1.5]
        u = 0.5 + σ0 * z_val
        for hook in (cdf_ad_safe, logcdf_ad_safe, ccdf_ad_safe, logccdf_ad_safe)
            f = θ -> hook(
                AffineDistribution(θ[1], θ[2], Skellam(θ[3], θ[4])), u
            )
            g = gradient(f, θs)
            @test iszero(g[1])
            @test iszero(g[2])
            @test all(isfinite, g)
            g_inner = gradient(
                λ -> hook(
                    AffineDistribution(0.5, σ0, Skellam(λ[1], λ[2])), u
                ),
                [3.0, 1.5],
            )
            @test g[3:4] ≈ g_inner rtol = 1.0e-12
        end
    end
end

@testitem "UnivariateMixture log hooks are allocation-free and boundary-safe" begin
    using EpiAwareADTools
    using Distributions: Gamma, Beta, MixtureModel

    homog = MixtureModel([Gamma(2.0, 1.0), Gamma(3.0, 2.0)], [0.4, 0.6])
    alloc_logcdf(d, x) = @allocated logcdf_ad_safe(d, x)
    alloc_logccdf(d, x) = @allocated logccdf_ad_safe(d, x)
    alloc_logpdf(d, x) = @allocated logpdf_ad_safe(d, x)
    # Warm up first, then check zero heap allocation on second call.
    alloc_logcdf(homog, 1.5)
    alloc_logccdf(homog, 1.5)
    alloc_logpdf(homog, 1.5)
    @test alloc_logcdf(homog, 1.5) == 0
    @test alloc_logccdf(homog, 1.5) == 0
    @test alloc_logpdf(homog, 1.5) == 0

    zero_wt = MixtureModel([Gamma(2.0, 1.0), Beta(2.0, 3.0)], [0.0, 1.0])
    @test logcdf_ad_safe(zero_wt, 0.4) ≈ logcdf_ad_safe(Beta(2.0, 3.0), 0.4)
    @test logccdf_ad_safe(zero_wt, 0.4) ≈ logccdf_ad_safe(Beta(2.0, 3.0), 0.4)
    @test logpdf_ad_safe(zero_wt, 0.4) ≈
        logpdf_ad_safe(Beta(2.0, 3.0), 0.4)
    @test logcdf_ad_safe(homog, -1.0) === -Inf
    @test logccdf_ad_safe(homog, -1.0) === 0.0
    @test logpdf_ad_safe(homog, -1.0) === -Inf
end

@testitem "Poisson hooks infer concrete return types" begin
    using EpiAwareADTools, Distributions, Test

    for T in (Float32, Float64), x in (3, 3.0, Float32(3))
        d = Poisson(T(2.5))
        @test @inferred(cdf_ad_safe(d, x)) isa AbstractFloat
        @test @inferred(ccdf_ad_safe(d, x)) isa AbstractFloat
        @test @inferred(logcdf_ad_safe(d, x)) isa AbstractFloat
        @test @inferred(pdf_ad_safe(d, x)) isa AbstractFloat
    end
end

@testitem "quantile_ad_safe returns the support bound at the edge instead of NaN" begin
    using EpiAwareADTools, Distributions, ForwardDiff, Test

    d = Beta(0.5, 0.5)
    # Upper edge: the plain quantile rounds to exactly 1.0.
    p_hi = 1 - 1.0e-10
    @test quantile(d, p_hi) == 1.0
    @test quantile_ad_safe(d, p_hi) == 1.0
    g_hi = ForwardDiff.gradient(
        v -> quantile_ad_safe(Beta(v[1], v[2]), p_hi), [0.5, 0.5]
    )
    @test all(!isnan, g_hi)
    @test !isnan(ForwardDiff.derivative(p -> quantile_ad_safe(d, p), p_hi))
    # Deep lower tail: the stock `Beta` quantile is not a root here, so the
    # Newton step would leave the support; the plain quantile is returned.
    p_lo = 1.0e-200
    @test quantile_ad_safe(d, p_lo) == quantile(d, p_lo)
    @test isfinite(quantile_ad_safe(d, p_lo))
    g_lo = ForwardDiff.gradient(
        v -> quantile_ad_safe(Beta(v[1], v[2]), p_lo), [0.5, 0.5]
    )
    @test all(!isnan, g_lo)
    @test !isnan(ForwardDiff.derivative(p -> quantile_ad_safe(d, p), p_lo))
    # An interior point is unchanged.
    @test quantile_ad_safe(d, 0.3) ≈ quantile(d, 0.3) rtol = 1.0e-10
end

@testitem "quantile_ad_safe leaves discrete mixtures on the generic path" begin
    using EpiAwareADTools, Distributions, Test

    m = MixtureModel([Poisson(2.0), Poisson(6.0)], [0.5, 0.5])
    @test !(typeof(m) <: EpiAwareADTools._IFT_QUANTILE_FAMILIES)
    c = MixtureModel([Gamma(2.0, 1.0), Gamma(3.0, 2.0)], [0.4, 0.6])
    @test typeof(c) <: EpiAwareADTools._IFT_QUANTILE_FAMILIES
end

@testitem "Beta survival hooks infer concrete return types" begin
    using EpiAwareADTools, Distributions, Test

    for T in (Float32, Float64), x in (0.3, 0.9, 0.3f0, 0.9f0, 1)
        d = Beta(T(2.0), T(1.5))
        @test @inferred(ccdf_ad_safe(d, x)) isa AbstractFloat
        @test @inferred(logccdf_ad_safe(d, x)) isa AbstractFloat
    end
    # Both sides of the reflection agree with the stock evaluators.
    d = Beta(2.0, 1.5)
    for x in (0.05, 0.3, 0.5, 0.7, 0.95, 1 - 1.0e-12)
        @test ccdf_ad_safe(d, x) ≈ ccdf(d, x) rtol = 1.0e-10
        @test logccdf_ad_safe(d, x) ≈ logccdf(d, x) rtol = 1.0e-10
    end
end

@testitem "a sharp Weibull law far past its scale" begin
    using EpiAwareADTools, Distributions, ForwardDiff

    d = Weibull(1.0e6, 5.0)
    # All the mass is below the point. The stock `pdf` is `Inf * 0` here.
    for (hook, value) in (
            (cdf_ad_safe, 1.0), (ccdf_ad_safe, 0.0),
            (logcdf_ad_safe, 0.0), (pdf_ad_safe, 0.0),
        )
        @test hook(d, 5.005) == value
        f = p -> hook(Weibull(p[1], p[2]), 5.005)
        @test ForwardDiff.gradient(f, [1.0e6, 5.0]) == [0.0, 0.0]
    end
    @test cdf_ad_safe(d, Inf) == 1
    @test logccdf_ad_safe(d, 5.005) < -1.0e200
    @test isfinite(logccdf_ad_safe(d, 5.005))
    @test logpdf_ad_safe(d, 5.005) < -1.0e200
end
