@testitem "has_own_method tells a typed method from a catch-all" begin
    using EpiAwareADTools: has_own_method
    using Distributions: Distributions, Normal, quantile, mean

    struct Duck end

    @test has_own_method(quantile, Tuple{Normal{Float64}, Float64})
    @test has_own_method(mean, Tuple{Vector{Float64}})
    # A duck type reaches only the untyped `Statistics.quantile(itr, p)` and
    # `Statistics.mean(itr)`.
    @test !has_own_method(quantile, Tuple{Duck, Float64})
    @test !has_own_method(mean, Tuple{Duck})
    # No method at all.
    @test !has_own_method(sin, Tuple{Duck})
end

@testitem "has_own_method sees a method defined after a first call" begin
    using EpiAwareADTools: has_own_method
    using Distributions: Distributions, quantile

    struct Late end

    types = Tuple{Late, Float64}
    @test !has_own_method(quantile, types)
    before = Base.get_world_counter()
    @eval Distributions.quantile(::Late, ::Float64) = 1.0
    @test Base.invokelatest(has_own_method, quantile, types)
    # A lookup from the world before the definition does not see the method, as
    # a call made from that world would not dispatch to it.
    @test !Base.invoke_in_world(before, has_own_method, quantile, types)
    @test Base.invokelatest(has_own_method, quantile, types)
end

@testitem "has_own_method infers and a cached read does not allocate" begin
    using EpiAwareADTools: has_own_method
    using Distributions: Normal, quantile

    types = Tuple{Normal{Float64}, Float64}
    @test @inferred(has_own_method(quantile, types)) isa Bool

    read() = has_own_method(quantile, Tuple{Normal{Float64}, Float64})
    read()
    @test (@allocated read()) == 0
end
