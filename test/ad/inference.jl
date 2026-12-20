# Enzyme forward can return a wrong gradient without an error for an objective
# that infers `Any`. This checks that every scenario objective infers a concrete
# return type, so the AD scenarios do not rely on a result that cannot be
# trusted. It belongs to no backend, so `runtests.jl` runs it in the first
# backend's job through its `:ad_extensions` tag.
@testitem "Scenario objectives infer a concrete return type" tags = [
    :ad, :ad_extensions,
] begin
    using ADFixtures
    using DifferentiationInterface: Constant

    # The check itself: a stable objective passes, and one that infers `Any`
    # fails.
    stable(θ, o) = sum(θ) + sum(o)
    function unstable(θ, o)
        acc = Any[0.0]
        for i in 1:3
            acc[1] = acc[1] + θ[1]^i * o[1]
        end
        return acc[1]
    end
    @test ADFixtures.infers_concretely(stable, [1.0], (Constant([2.0]),))
    @test !ADFixtures.infers_concretely(unstable, [1.0], (Constant([2.0]),))

    uninferred = Set(ADFixtures.uninferred_scenarios())
    known = ADFixtures.known_uninferred_scenarios()
    # A new objective that infers `Any` fails here.
    @test isempty(setdiff(uninferred, keys(known)))
    # An entry that now infers is stale, so remove it from the list.
    @test isempty(setdiff(keys(known), uninferred))
end
