@testitem "shared vocabulary fallbacks" begin
    using EpiAwareADTools, Distributions, Test

    d = Gamma(2.0, 1.5)
    @test occurrence_probability(d) == 1.0
    @test @inferred(occurrence_probability(d)) isa Float64
    @test get_dist(d) === d
    @test get_dist_recursive(d) === d
end

@testitem "shared vocabulary accepts downstream methods" begin
    using EpiAwareADTools, Distributions, Test

    struct Wrap{D}
        inner::D
    end
    EpiAwareADTools.get_dist(w::Wrap) = w.inner
    EpiAwareADTools.get_dist_recursive(w::Wrap) = get_dist_recursive(get_dist(w))
    w = Wrap(Wrap(Normal()))
    @test get_dist(w) isa Wrap
    @test get_dist_recursive(w) === Normal()
end
