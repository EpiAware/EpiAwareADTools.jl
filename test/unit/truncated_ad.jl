@testitem "truncated_ad_safe drops a bound at or beyond the support edge" begin
    using EpiAwareADTools, Distributions, Test

    e = Exponential(2.0)
    @test truncated_ad_safe(e; lower = 0.0) === e
    @test truncated_ad_safe(e; lower = -1.0) === e
    @test truncated_ad_safe(e; upper = Inf) === e
    @test truncated_ad_safe(e; lower = 0.0, upper = Inf) === e
    @test truncated_ad_safe(e, nothing, nothing) === e

    d = truncated_ad_safe(e; lower = 0.0, upper = 5.0)
    @test d isa Distributions.Truncated
    @test d.lower === nothing
    @test d.upper == 5.0

    n = Normal(0.0, 1.0)
    @test truncated_ad_safe(n; lower = -Inf, upper = 1.0).lower === nothing

    # Interior bounds are the stock constructor's result.
    stock = truncated(e, 0.5, 4.0)
    safe = truncated_ad_safe(e, 0.5, 4.0)
    for x in (0.7, 1.5, 3.9)
        @test logpdf(safe, x) == logpdf(stock, x)
        @test cdf(safe, x) == cdf(stock, x)
    end
    @test quantile(safe, 0.4) == quantile(stock, 0.4)

    # Keyword and positional forms agree.
    kw = truncated_ad_safe(e; lower = 0.5, upper = 4.0)
    @test logpdf(kw, 1.5) == logpdf(safe, 1.5)

    # Discrete distributions use the same rule.
    @test truncated_ad_safe(Poisson(3.0); lower = 0) === Poisson(3.0)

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
