@testitem "cdf_bracket_quantile matches quantile on bounded, half-bounded and unbounded support" begin
    using EpiAwareADTools, Distributions

    @test cdf_bracket_quantile(Uniform(2.0, 5.0), 0.25) ≈ 2.75 atol = 1.0e-9
    @test cdf_bracket_quantile(Gamma(2.0, 1.5), 0.5) ≈ quantile(Gamma(2.0, 1.5), 0.5) rtol = 1.0e-9
    @test cdf_bracket_quantile(Normal(1.0, 2.0), 0.9) ≈ quantile(Normal(1.0, 2.0), 0.9) rtol = 1.0e-9
    @test cdf_bracket_quantile(Normal(-300.0, 1.0), 0.5) ≈ -300.0 atol = 1.0e-6
    # Left-bounded above (upper support finite only).
    d = Uniform(-3.0, -1.0)
    @test cdf_bracket_quantile(d, 0.5) ≈ -2.0 atol = 1.0e-9
end

@testitem "cdf_bracket_quantile strips AD values and is type stable" begin
    using EpiAwareADTools, Distributions, Test

    @test @inferred(cdf_bracket_quantile(Gamma(2.0, 1.5), 0.5)) isa Float64
    @test @inferred(cdf_bracket_quantile(Gamma(2.0f0, 1.5f0), 0.5f0)) isa Float64
end

@testitem "cdf_bracket_quantile accepts a cdf-only duck type and propagates other errors" begin
    using EpiAwareADTools, Distributions, Test

    struct CdfOnly end
    Distributions.cdf(::CdfOnly, x::Real) = clamp(x, 0.0, 1.0)
    @test cdf_bracket_quantile(CdfOnly(), 0.3) ≈ 0.3 atol = 1.0e-9
    @test_throws DomainError cdf_bracket_quantile(CdfOnly(), 1.5)

    struct BadCdf end
    @test_throws MethodError cdf_bracket_quantile(BadCdf(), 0.5)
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
