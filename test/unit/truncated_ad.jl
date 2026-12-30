@testitem "truncated_ad_safe keeps a bound at the support edge but adds no mass" begin
    using EpiAwareADTools, Distributions, Test

    e = Exponential(2.0)
    @test truncated_ad_safe(e, nothing, nothing) === e
    @test truncated_ad_safe(e; upper = Inf).upper == Inf

    # A bound at or beyond the edge leaves the mass of the other bound alone.
    edges = (
        truncated_ad_safe(e; lower = 0.0), truncated_ad_safe(e; lower = -1.0),
    )
    for edge in edges
        @test edge isa Distributions.Truncated
        @test edge.tp == 1
        @test edge.lcdf == 0
        @test logpdf(edge, 1.5) ≈ logpdf(e, 1.5) rtol = 1.0e-14
    end
    d = truncated_ad_safe(e; lower = 0.0, upper = 5.0)
    @test d isa Distributions.Truncated
    @test d.lower == 0.0
    @test d.upper == 5.0
    @test d.tp ≈ cdf(e, 5.0) rtol = 1.0e-14

    n = Normal(0.0, 1.0)
    @test truncated_ad_safe(n; lower = -Inf, upper = 1.0).lower == -Inf
    @test truncated_ad_safe(n; lower = -Inf, upper = 1.0).tp ≈ cdf(n, 1.0)

    # Interior bounds give the stock constructor's result.
    stock = truncated(e, 0.5, 4.0)
    safe = truncated_ad_safe(e, 0.5, 4.0)
    for x in (0.7, 1.5, 3.9)
        @test logpdf(safe, x) ≈ logpdf(stock, x) rtol = 1.0e-14
        @test cdf(safe, x) ≈ cdf(stock, x) rtol = 1.0e-14
    end
    @test quantile(safe, 0.4) ≈ quantile(stock, 0.4) rtol = 1.0e-14

    # Keyword and positional forms agree.
    kw = truncated_ad_safe(e; lower = 0.5, upper = 4.0)
    @test logpdf(kw, 1.5) ≈ logpdf(safe, 1.5) rtol = 1.0e-14

    # Discrete distributions use the same rule.
    p0 = truncated_ad_safe(Poisson(3.0); lower = 0)
    @test p0.tp == 1
    @test logpdf(p0, 2) ≈ logpdf(Poisson(3.0), 2) rtol = 1.0e-14

    @test_throws ArgumentError truncated_ad_safe(e; lower = 3.0, upper = 1.0)
end

@testitem "truncated_ad_safe gradients are finite and match finite differences at the support edge" begin
    using EpiAwareADTools, Distributions, ForwardDiff, Test

    function central_difference(f, θ; h = 1.0e-6)
        return map(eachindex(θ)) do i
            up = copy(θ)
            down = copy(θ)
            up[i] += h
            down[i] -= h
            (f(up) - f(down)) / 2h
        end
    end

    obs = [0.5, 1.2, 2.5, 3.8, 5.1]
    # Log-likelihood of `obs` under `truncated_ad_safe(dist; bounds...)`.
    loglik(dist; bounds...) =
        sum(x -> logpdf(truncated_ad_safe(dist; bounds...), x), obs)
    cases = [
        (
            "Exponential lower = 0",
            θ -> loglik(Exponential(θ[1]); lower = 0.0), [2.0],
        ),
        (
            "LogNormal upper = Inf",
            θ -> loglik(LogNormal(θ[1], θ[2]); upper = Inf), [0.3, 0.8],
        ),
        (
            "LogNormal both edges",
            θ -> loglik(LogNormal(θ[1], θ[2]); lower = 0.0, upper = Inf),
            [0.3, 0.8],
        ),
        (
            "Weibull upper = Inf",
            θ -> loglik(Weibull(θ[1], θ[2]); upper = Inf), [1.5, 2.0],
        ),
        (
            "Exponential lower = 0, interior upper",
            θ -> loglik(Exponential(θ[1]); lower = 0.0, upper = 6.0), [2.0],
        ),
        (
            "LogNormal interior bounds",
            θ -> loglik(LogNormal(θ[1], θ[2]); lower = 0.4, upper = 6.0),
            [0.3, 0.8],
        ),
    ]
    for (name, f, θ) in cases
        g = ForwardDiff.gradient(f, θ)
        @test all(isfinite, g)
        @test g ≈ central_difference(f, θ) rtol = 1.0e-5
    end

    # A bound strictly inside the support is differentiated; one at the edge
    # contributes no derivative.
    fl(l) = logpdf(truncated_ad_safe(Exponential(2.0); lower = l), 1.5)
    fd_l = (fl(0.5 + 1.0e-6) - fl(0.5 - 1.0e-6)) / 2.0e-6
    @test ForwardDiff.derivative(fl, 0.5) ≈ fd_l rtol = 1.0e-5
    @test ForwardDiff.derivative(fl, 0.0) == 0.0
end

@testitem "truncated_ad_safe mass matches the stock constructor in the bulk" begin
    using EpiAwareADTools, Distributions, Test

    cases = [
        (Gamma(3.0, 1.0), 1.0, 6.0), (Beta(2.0, 3.0), 0.2, 0.7),
        (Normal(0.0, 1.0), -1.0, 2.0), (Poisson(3.0), 1, 6),
    ]
    for (d, l, u) in cases
        safe = truncated_ad_safe(d, l, u)
        stock = truncated(d, l, u)
        @test typeof(safe) == typeof(stock)
        @test safe.logtp ≈ stock.logtp rtol = 1.0e-13
        @test safe.lcdf ≈ stock.lcdf rtol = 1.0e-13
        @test safe.ucdf ≈ stock.ucdf rtol = 1.0e-13
        # One-sided forms.
        @test truncated_ad_safe(d; lower = l).logtp ≈
            truncated(d; lower = l).logtp rtol = 1.0e-13
        @test truncated_ad_safe(d; upper = u).logtp ≈
            truncated(d; upper = u).logtp rtol = 1.0e-13
    end
end

@testitem "truncated_ad_safe builds the mass through the log-space tail rules" begin
    using EpiAwareADTools, Distributions, ForwardDiff, Test

    function central_difference(f, θ; h = 1.0e-6)
        return map(eachindex(θ)) do i
            up = copy(θ)
            dn = copy(θ)
            δ = h * max(1, abs(θ[i]))
            up[i] += δ
            dn[i] -= δ
            (f(up) - f(dn)) / (2δ)
        end
    end

    # A bound deep in the left tail, where the probability underflows: the
    # stock constructor cannot be differentiated here, the hook-built one can.
    function deep(dist)
        return θ -> logpdf(truncated_ad_safe(dist(θ); upper = 1.0e-8), 5.0e-9)
    end
    deep_gamma = deep(θ -> Gamma(θ[1], θ[2]))
    deep_beta = deep(θ -> Beta(θ[1], θ[2]))
    for (f, θ) in ((deep_gamma, [60.0, 1.0]), (deep_beta, [60.0, 2.0]))
        g = ForwardDiff.gradient(f, θ)
        @test isfinite(f(θ))
        @test all(isfinite, g)
        @test g ≈ central_difference(f, θ) rtol = 1.0e-5
    end

    # Two bounds in the right tail: the mass is a survival difference.
    function right(θ)
        d = truncated_ad_safe(Gamma(θ[1], θ[2]); lower = 30.0, upper = 40.0)
        return logpdf(d, 35.0)
    end
    @test ForwardDiff.gradient(right, [3.0, 1.0]) ≈
        central_difference(right, [3.0, 1.0]) rtol = 1.0e-5

    # `Q(3, x) = e^{-x} (1 + x + x^2 / 2)` for a unit-scale Gamma of shape 3.
    q(x) = exp(-x) * (1 + x + x^2 / 2)
    exact = log(q(big(30.0)) - q(big(40.0)))
    d = truncated_ad_safe(Gamma(3.0, 1.0); lower = 30.0, upper = 40.0)
    @test d.logtp ≈ Float64(exact) rtol = 1.0e-12
end

@testitem "truncated_ad_safe return type does not depend on the bound values" begin
    using EpiAwareADTools, Distributions, Test

    e = Exponential(2.0)
    @inferred truncated_ad_safe(e; lower = 0.0, upper = 6.0)
    @inferred truncated_ad_safe(e; lower = 0.5, upper = 6.0)
    @inferred truncated_ad_safe(e; lower = 0.0)
    @inferred truncated_ad_safe(e; upper = Inf)
    @inferred truncated_ad_safe(e; lower = 0.5)
    @inferred truncated_ad_safe(Poisson(3.0); lower = 0, upper = 9)
    @test typeof(truncated_ad_safe(e; lower = 0.0, upper = 6.0)) ===
        typeof(truncated_ad_safe(e; lower = 0.5, upper = 6.0))
    @test typeof(truncated_ad_safe(e; lower = 0.0)) ===
        typeof(truncated_ad_safe(e; lower = 0.5))
end

@testitem "CDF hooks of a truncated continuous law" begin
    using EpiAwareADTools, Distributions, Test

    bases = (Gamma(2.5, 2.0), LogNormal(1.0, 0.5))
    bounds = ((1.0, 8.0), (nothing, 8.0), (1.0, nothing))
    for base in bases, (lower, upper) in bounds
        d = truncated(base; lower = lower, upper = upper)
        lo = isnothing(lower) ? 0.0 : lower
        hi = isnothing(upper) ? Inf : upper
        mass = cdf(base, hi) - cdf(base, lo)
        for x in (0.0, 0.5, 1.0, 3.0, 8.0, 20.0)
            p = (cdf(base, clamp(x, lo, hi)) - cdf(base, lo)) / mass
            @test cdf_ad_safe(d, x) ≈ p atol = 1.0e-12
            @test ccdf_ad_safe(d, x) ≈ 1 - p atol = 1.0e-12
            @test exp(logcdf_ad_safe(d, x)) ≈ p atol = 1.0e-12
            @test exp(logccdf_ad_safe(d, x)) ≈ 1 - p atol = 1.0e-12
        end
    end
end

@testitem "CDF hooks of a truncated count sum its pmf" begin
    using EpiAwareADTools, Distributions, Test

    bases = (Poisson(3.0), NegativeBinomial(2.0, 0.4), Binomial(20, 0.3))
    bounds = ((1, 8), (nothing, 8), (1, nothing))
    for base in bases, (lower, upper) in bounds
        d = truncated(base; lower = lower, upper = upper)
        kept = filter(
            k -> (isnothing(lower) || k >= lower) &&
                (isnothing(upper) || k <= upper),
            0:200
        )
        mass = sum(k -> pdf(base, k), kept)
        # The sum of the pmf over the kept counts that satisfy `keep`.
        prob(keep) = sum(k -> pdf(base, k), filter(keep, kept); init = 0.0) /
            mass
        for x in (0.0, 0.5, 1.0, 3.0, 8.0, 20.0)
            below, above = prob(<=(x)), prob(>(x))
            @test cdf_ad_safe(d, x) ≈ below atol = 1.0e-12
            @test ccdf_ad_safe(d, x) ≈ above atol = 1.0e-12
            @test exp(logcdf_ad_safe(d, x)) ≈ below atol = 1.0e-12
            @test exp(logccdf_ad_safe(d, x)) ≈ above atol = 1.0e-12
            @test cdf_ad_safe(d, x) + ccdf_ad_safe(d, x) ≈ 1 atol = 1.0e-12
        end
    end
end

@testitem "CDF hooks of a truncated Gamma differentiate" begin
    using EpiAwareADTools, Distributions, ForwardDiff, Test

    θ = [2.5, 2.0]
    hooks = (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe)
    bounds = ((1.0, 12.0), (nothing, 12.0), (1.0, nothing))
    for hook in hooks, (lower, upper) in bounds
        f(t) = hook(
            truncated(Gamma(t[1], t[2]); lower = lower, upper = upper), 3.0
        )
        h = 1.0e-6
        fd = map(1:2) do i
            e = [j == i ? h : 0.0 for j in 1:2]
            (f(θ + e) - f(θ - e)) / 2h
        end
        @test ForwardDiff.gradient(f, θ) ≈ fd rtol = 1.0e-6
    end
end

@testitem "CDF hooks of a truncated Gamma hold far into both tails" begin
    using EpiAwareADTools, Distributions, Test

    # For an integer shape the survival is a finite Poisson sum.
    survival(u) = isinf(u) ? big(0.0) :
        exp(-big(u) / 2) * sum((big(u) / 2)^j / factorial(big(j)) for j in 0:2)
    cases = (
        (0, 200, 3.0), (0, 152, 150.0), (0, 82, 80.0), (0, 70, 68.0),
        (150, Inf, 151.0), (150, 152, 151.0), (1.0e-6, 12, 2.0e-6),
        (30, 40, 31.0), (1, Inf, 60.0),
    )
    for (lower, upper, x) in cases
        d = truncated(
            Gamma(3.0, 2.0); lower = lower == 0 ? nothing : lower,
            upper = isinf(upper) ? nothing : upper
        )
        mass = survival(lower) - survival(upper)
        below = (survival(lower) - survival(x)) / mass
        above = (survival(x) - survival(upper)) / mass
        @test logcdf_ad_safe(d, x) ≈ Float64(log(below)) rtol = 1.0e-9
        @test logccdf_ad_safe(d, x) ≈ Float64(log(above)) rtol = 1.0e-9
        @test cdf_ad_safe(d, x) ≈ Float64(below) rtol = 1.0e-9
        @test ccdf_ad_safe(d, x) ≈ Float64(above) rtol = 1.0e-9
    end
end

# A law from outside `Distributions` is called behind an inference barrier.
@testitem "hooks of a truncated outside law match its Gamma" begin
    using EpiAwareADTools, Distributions, ForwardDiff, Test

    struct Wrapped{D} <: ContinuousUnivariateDistribution
        inner::D
    end
    Distributions.partype(d::Wrapped) = partype(d.inner)
    Distributions.minimum(d::Wrapped) = minimum(d.inner)
    Distributions.maximum(d::Wrapped) = maximum(d.inner)
    for f in (:logcdf, :logccdf, :cdf, :ccdf, :logpdf)
        hook = Symbol(f, :_ad_safe)
        @eval EpiAwareADTools.$hook(d::Wrapped, x::Real) =
            EpiAwareADTools.$hook(d.inner, x)
    end

    law(θ, lower, upper, wrap) = truncated_ad_safe(
        wrap(Gamma(θ[1], θ[2])), lower, upper
    )
    θ = [2.0, 1.5]
    hooks = (cdf_ad_safe, ccdf_ad_safe, logcdf_ad_safe, logccdf_ad_safe)
    windows = ((nothing, 15.0), (1.0, nothing), (1.0, 15.0))
    for (lower, upper) in windows, hook in hooks,
            x in (0.5, 1.0, 3.0, 9.0, 15.0, 20.0)

        @inferred hook(law(θ, lower, upper, Wrapped), x)
        wrapped = v -> hook(law(v, lower, upper, Wrapped), x)
        plain = v -> hook(law(v, lower, upper, identity), x)
        @test wrapped(θ) ≈ plain(θ) rtol = 1.0e-10 atol = 1.0e-12
        want = ForwardDiff.gradient(plain, θ)
        got = ForwardDiff.gradient(wrapped, θ)
        @test got ≈ want rtol = 1.0e-8 atol = 1.0e-10
    end
end

@testitem "an order statistic's ends infer" begin
    using EpiAwareADTools: logpdf_ad_safe
    using Distributions: Logistic, OrderStatistic, logpdf
    using Test: @inferred

    d = OrderStatistic(2.0 + 0.8 * Logistic(), 3, 2)
    @test @inferred(logpdf_ad_safe(d, 2.0)) ≈ logpdf(d, 2.0)
end
