# Value-level tests for the log-space Gamma and Beta tail evaluators. They pin
# agreement with the stock evaluators where those are accurate, finite and
# analytically checked values where the probability underflows, and type
# stability. Gradient coverage lives in the `:ad` items under `test/ad/`.

@testitem "log-space Gamma and Beta agree with stock evaluators" begin
    using EpiAwareADTools
    using EpiAwareADTools: _gamma_logcdf, _beta_logcdf, _beta_logccdf
    using Distributions: Gamma, Beta, logcdf, logccdf

    for (k, θ, x) in (
            (2.3, 1.7, 0.4), (5.0, 2.0, 3.2), (0.8, 1.0, 0.05),
            (30.0, 1.0, 20.0),
        )
        ref = logcdf(Gamma(k, θ), x)
        @test _gamma_logcdf(k, θ, x) ≈ ref rtol = 1.0e-10
        @test logcdf_ad_safe(Gamma(k, θ), x) ≈ ref rtol = 1.0e-10
    end
    for (α, β, x) in (
            (2.0, 3.0, 0.3), (0.7, 1.9, 0.5), (5.0, 2.0, 0.9),
            (20.0, 30.0, 0.4),
        )
        ref_cdf = logcdf(Beta(α, β), x)
        ref_ccdf = logccdf(Beta(α, β), x)
        @test _beta_logcdf(α, β, x) ≈ ref_cdf rtol = 1.0e-10
        @test _beta_logccdf(α, β, x) ≈ ref_ccdf rtol = 1.0e-10
        @test logccdf_ad_safe(Beta(α, β), x) ≈ ref_ccdf rtol = 1.0e-10
    end
end

@testitem "log-space tails are finite where the stock evaluators underflow" begin
    using EpiAwareADTools
    using Distributions: Gamma, Beta, logcdf, logccdf

    # `log` of the probability returns -Inf here; log P is of order a log z.
    @test log(EpiAwareADTools._gamma_cdf(60.0, 1.0, 1.0e-8)) == -Inf
    @test logcdf_ad_safe(Gamma(60.0, 1.0), 1.0e-8) ≈
        -1293.869018 rtol = 1.0e-10
    @test log(EpiAwareADTools._beta_cdf(60.0, 2.0, 1.0e-8)) == -Inf
    @test logcdf_ad_safe(Beta(60.0, 2.0), 1.0e-8) ≈
        -1101.12997078 rtol = 1.0e-10
    @test log1p(-EpiAwareADTools._beta_cdf(2.0, 60.0, 1 - 1.0e-8)) == -Inf
    @test logccdf_ad_safe(Beta(2.0, 60.0), 1 - 1.0e-8) ≈
        -1101.12997048 rtol = 1.0e-10

    # Mirror symmetry of the Beta tail.
    @test EpiAwareADTools._beta_logccdf(2.0, 60.0, 0.3) ≈
        EpiAwareADTools._beta_logcdf(60.0, 2.0, 0.7) rtol = 1.0e-12
end

@testitem "log-space value_and_partials match finite differences" begin
    using EpiAwareADTools

    function fd(f, args...; h = 1.0e-6)
        out = zeros(length(args))
        for i in eachindex(args)
            up = collect(args)
            dn = collect(args)
            δ = h * max(1, abs(args[i]))
            up[i] += δ
            dn[i] -= δ
            out[i] = (f(up...) - f(dn...)) / (2δ)
        end
        return out
    end

    for (f, vp, args) in (
            (
                EpiAwareADTools._gamma_logcdf,
                EpiAwareADTools._gamma_logcdf_value_and_partials,
                (60.0, 1.0, 1.0e-8),
            ),
            (
                EpiAwareADTools._beta_logcdf,
                EpiAwareADTools._beta_logcdf_value_and_partials,
                (60.0, 2.0, 1.0e-8),
            ),
            (
                EpiAwareADTools._beta_logccdf,
                EpiAwareADTools._beta_logccdf_value_and_partials,
                (2.0, 60.0, 1 - 1.0e-8),
            ),
        )
        v, ∂... = vp(args...)
        @test v ≈ f(args...)
        @test all(isfinite, ∂)
    end

    # Moderate regime, where central differences are accurate.
    for (f, vp, args) in (
            (
                EpiAwareADTools._gamma_logcdf,
                EpiAwareADTools._gamma_logcdf_value_and_partials,
                (3.0, 1.5, 2.0),
            ),
            (
                EpiAwareADTools._beta_logcdf,
                EpiAwareADTools._beta_logcdf_value_and_partials,
                (2.0, 3.0, 0.4),
            ),
            (
                EpiAwareADTools._beta_logccdf,
                EpiAwareADTools._beta_logccdf_value_and_partials,
                (2.0, 3.0, 0.8),
            ),
        )
        _, ∂... = vp(args...)
        @test collect(∂) ≈ fd(f, args...) rtol = 1.0e-5
    end
end

@testitem "log-space evaluators are type stable" begin
    using EpiAwareADTools: _gamma_logcdf, _beta_logcdf, _beta_logccdf
    using Test: @inferred

    for T in (Float32, Float64)
        @test @inferred(_gamma_logcdf(T(60), T(1), T(1.0e-3))) isa T
        @test @inferred(_beta_logcdf(T(60), T(2), T(1.0e-3))) isa T
        @test @inferred(_beta_logccdf(T(2), T(60), T(0.999))) isa T
    end
end

@testitem "log-space series do not truncate at large shapes" begin
    using EpiAwareADTools
    using SpecialFunctions: gamma_inc

    # The probability is near 1e-160: representable, below the series floor,
    # and the series needs more terms than a fixed cap would allow.
    k = 1.0e11
    x = k - 9.0e6
    @test EpiAwareADTools._gamma_logcdf(k, 1.0, x) ≈
        log(gamma_inc(k, x)[1]) rtol = 1.0e-4

    # The value the AD rules see is the value of the non-AD path.
    α = 1.0e12
    xb = 0.5 - 19.5 * 0.5 / sqrt(2α + 1)
    @test first(EpiAwareADTools._beta_logcdf_value_and_partials(α, α, xb)) ==
        EpiAwareADTools._beta_logcdf(α, α, xb)
end

@testitem "Gamma log survival past underflow at a large shape" begin
    using EpiAwareADTools: _gamma_logccdf
    using ForwardDiff

    # (shape, scale, x, log survival, its shape derivative), from a quadrature
    # of the upper integral in `BigFloat`.
    cases = (
        (1.0e4, 1.0e-3, 20.0, -3074.052511368639, 0.6932971414272364),
        (1.0e5, 1.0e-4, 12.0, -1772.9105845769218, 0.18237652684494798),
        (1.0e5, 1.0e-4, 14.0, -6358.53553672441, 0.33650223225629516),
        (1.0e5, 1.0e-4, 20.0, -30691.957366099192, 0.6931621801683125),
        (60.0, 1.0, 900.0, -683.1248179205969, 2.7175941350602755),
        (2.5, 2.0, 1600.0, -790.2558908611384, 5.982705864861102),
    )
    for (k, θ, x, value, dk) in cases
        @test _gamma_logccdf(k, θ, x) ≈ value rtol = 1.0e-10
        f = a -> _gamma_logccdf(a, θ, x)
        @test ForwardDiff.derivative(f, k) ≈ dk rtol = 1.0e-10
    end
    @test _gamma_logccdf(2.0, 1.0, Inf) == -Inf
    low = _gamma_logccdf(100.0f0, 0.01f0, 8.0f0)
    @test low isa Float32
    @test low ≈ _gamma_logccdf(100.0, 0.01, 8.0) rtol = 1.0e-5
end
