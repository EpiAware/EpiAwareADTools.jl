@testitem "count CDF hooks match sums of the pmf far into both tails" begin
    using EpiAwareADTools, Distributions, Test

    # P(X = k) in BigFloat for k = 0:n, by the ratio of successive terms.
    function pmf(d::Poisson, n)
        λ = big(d.λ)
        t = exp(-λ)
        return [t; accumulate((t, k) -> t * λ / k, 1:n; init = t)]
    end
    function pmf(d::NegativeBinomial, n)
        r, p = big(d.r), big(d.p)
        t = p^r
        terms = accumulate(
            (t, k) -> t * (k - 1 + r) / k * (1 - p), 1:n; init = t
        )
        return [t; terms]
    end
    function pmf(d::Binomial, n)
        p = big(d.p)
        t = (1 - p)^d.n
        terms = accumulate(
            (t, k) -> t * (d.n - k + 1) / k * p / (1 - p), 1:(d.n); init = t
        )
        return [t; terms]
    end

    laws = (
        Poisson(0.01), Poisson(3.0), Poisson(80.0),
        NegativeBinomial(0.5, 0.2), NegativeBinomial(20.0, 0.7),
        Binomial(30, 0.01), Binomial(30, 0.6),
    )
    for d in laws
        p = pmf(d, 3000)
        for k in (0, 1, 5, 29, 30, 60, 150)
            below = Float64(sum(p[1:min(k + 1, end)]))
            above = Float64(sum(p[(k + 2):end]; init = big(0.0)))
            u = k + 0.5
            @test cdf_ad_safe(d, u) ≈ below rtol = 1.0e-10
            @test ccdf_ad_safe(d, u) ≈ above rtol = 1.0e-10
            @test logcdf_ad_safe(d, u) ≈ log(below) atol = 1.0e-10
            if above > 0
                @test logccdf_ad_safe(d, u) ≈ log(above) rtol = 1.0e-10
            end
        end
        @test cdf_ad_safe(d, -0.5) == 0
        @test ccdf_ad_safe(d, -0.5) == 1
        @test cdf_ad_safe(d, Inf) == 1
        @test ccdf_ad_safe(d, Inf) == 0
    end
end

@testitem "the Gamma survival keeps its precision in the upper tail" begin
    using EpiAwareADTools, Distributions, Test

    # For an integer shape the survival is a finite Poisson sum.
    function survival(k, θ, u)
        z = big(u) / θ
        terms = (z^j / factorial(big(j)) for j in 0:(k - 1))
        return Float64(exp(-z) * sum(terms))
    end
    for k in (1, 2, 7), u in (1.0, 20.0, 50.0, 300.0, 700.0)
        for d in (Gamma(k, 2.0), Erlang(k, 2.0))
            @test ccdf_ad_safe(d, u) ≈ survival(k, 2.0, u) rtol = 1.0e-10
        end
    end
    deep = ccdf_ad_safe(Chisq(4.0), 600.0)
    @test deep ≈ survival(2, 2.0, 600.0) rtol = 1.0e-10
    @test ccdf_ad_safe(Gamma(2.0, 1.0), Inf) == 0
    # `Beta(1, b)` has survival `(1 - u)^b`.
    for u in (1.0e-3, 0.1, 0.4, 0.9)
        @test ccdf_ad_safe(Beta(1.0, 200.0), u) ≈ (1 - u)^200 rtol = 1.0e-10
    end
end

@testitem "count CDF hooks at edge parameters and far above the mean" begin
    using EpiAwareADTools, Distributions, ForwardDiff, Test

    # A law with all its mass at one end.
    for (d, x, below) in (
            (Poisson(0.0), 0.0, 1.0), (Poisson(0.0), 3.0, 1.0),
            (Binomial(5, 0.0), 2.0, 1.0), (Binomial(5, 1.0), 2.0, 0.0),
            (Binomial(5, 1.0), 5.0, 1.0),
        )
        @test cdf_ad_safe(d, x) == below
        @test ccdf_ad_safe(d, x) == 1 - below
        @test logcdf_ad_safe(d, x) == log(below)
        @test logccdf_ad_safe(d, x) == log(1 - below)
    end

    # With size 1 the survival is `(1 - p)^(k + 1)`; here the mean is 1e6.
    p = 1 / (1 + 1.0e6)
    for k in (0.0, 1.0e6, 3.0e7)
        d = NegativeBinomial(1.0, p)
        @test logccdf_ad_safe(d, k) ≈ (k + 1) * log1p(-p) rtol = 1.0e-9
        g = ForwardDiff.derivative(
            q -> logccdf_ad_safe(NegativeBinomial(1.0, q), k), p
        )
        @test g ≈ -(k + 1) / (1 - p) rtol = 1.0e-7
    end

    # Far above the mean the survival is 0 and its log stays finite.
    for d in (Poisson(3.0), NegativeBinomial(2.0, 0.5))
        @test cdf_ad_safe(d, 1.0e5) == 1
        @test ccdf_ad_safe(d, 1.0e5) == 0
        @test isfinite(logccdf_ad_safe(d, 1000.0))
    end
end

@testitem "a truncated count far into the tail of its base law" begin
    using EpiAwareADTools, Distributions, Test

    # The base mass above 5000 underflows, so the masses `Truncated` stores do.
    base = NegativeBinomial(2, 0.3)
    d = truncated(base; lower = 5000)
    # P(X = k) is proportional to (k + 1) q^k, so the ratios to the term at
    # the bound are exact.
    q = big"0.7"
    term(j) = (5000 + j + 1) * q^j
    total = sum(term, 0:2000)
    below = Float64(sum(term, 0:1) / total)
    @test cdf_ad_safe(d, 5001.0) ≈ below rtol = 1.0e-9
    @test ccdf_ad_safe(d, 5001.0) ≈ 1 - below rtol = 1.0e-9
    @test logcdf_ad_safe(d, 5001.0) ≈ log(below) rtol = 1.0e-9
    @test logccdf_ad_safe(d, 5001.0) ≈ log1p(-below) rtol = 1.0e-9
end

@testitem "count hooks keep a Float32 law's type at an integer" begin
    using EpiAwareADTools, Distributions

    for d in (
            Poisson(3.0f0), NegativeBinomial(3.0f0, 0.4f0),
            Binomial(20, 0.2f0),
        )
        for hook in (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe)
            @test hook(d, 2) isa Float32
        end
    end
end

@testitem "count densities at the ends of the support" begin
    using EpiAwareADTools, Distributions
    using EpiAwareADTools: logpdf_ad_safe, pdf_ad_safe
    using Test: @inferred

    laws = (
        Poisson(0.0), Poisson(2.0f0), Binomial(5, 0.0), Binomial(5, 0.3f0),
        Binomial(5, 1.0), Binomial(0, 0.3),
    )
    for d in laws, k in (0, 5, 0.0, 5.0f0)
        for (safe, stock) in ((logpdf_ad_safe, logpdf), (pdf_ad_safe, pdf))
            @test @inferred(safe(d, k)) ≈ stock(d, k)
            @test safe(d, k) isa typeof(stock(d, k))
        end
    end
end
