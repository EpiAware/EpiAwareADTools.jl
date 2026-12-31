# What compiles and differentiates under Reactant. The gradients are Enzyme
# under Reactant. Not part of `Pkg.test`. Run it from the repository root:
#
#   julia --project=test/reactant -e 'using Pkg; Pkg.instantiate()'
#   julia --project=test/reactant test/reactant/runtests.jl

using Enzyme, Reactant, Test
using EpiAwareADTools: psd_sqrt

@testset "psd_sqrt compiles with Reactant" begin
    weights = [1.0 2.0 3.0; 4.0 5.0 6.0; 7.0 8.0 9.0]
    loss(Σ) = sum(weights .* psd_sqrt(Σ))
    # Full rank, then a zero second column, then rank one.
    cases = (
        (
            θ -> [θ[1] θ[2] θ[2]; θ[2] θ[1] θ[2]; θ[2] θ[2] θ[1]],
            [2.0, 0.5],
        ),
        (
            θ -> [θ[1] 0.0; θ[2] 0.0; θ[3] θ[4]] *
                [θ[1] θ[2] θ[3]; 0.0 0.0 θ[4]],
            [1.3, 0.7, -0.4, 0.9],
        ),
        (θ -> fill(θ[1], 3, 3), [2.0]),
    )
    for (Σ, θ) in cases
        f(p) = Reactant.@allowscalar loss(Σ(p))
        want = map(eachindex(θ)) do i
            h = 1.0e-6 .* (eachindex(θ) .== i)
            (loss(Σ(θ .+ h)) - loss(Σ(θ .- h))) / 2.0e-6
        end
        rθ = Reactant.to_rarray(θ)
        @test (@jit f(rθ)) ≈ loss(Σ(θ))
        reverse(p) = Enzyme.gradient(Enzyme.Reverse, Enzyme.Const(f), p)[1]
        forward(p) = Enzyme.gradient(Enzyme.Forward, Enzyme.Const(f), p)[1]
        @test Array(@jit reverse(rθ)) ≈ want rtol = 1.0e-5
        @test Float64.(collect(@jit forward(rθ))) ≈ want rtol = 1.0e-5
    end

    # No error can be thrown from a compiled program.
    for bad in (
            [1.0 2.0; 2.0 1.0], [0.0 1.0; 1.0 0.0], [-1.0 0.0; 0.0 1.0],
            [Inf 0.0; 0.0 1.0], [NaN 0.0; 0.0 1.0],
        )
        @test all(isnan, Array(@jit psd_sqrt(Reactant.to_rarray(bad))))
    end
    # A variance that rounding has left just below zero.
    nearly = Reactant.to_rarray([1.0 0.0; 0.0 -1.0e-17])
    @test Array(@jit psd_sqrt(nearly)) == [1.0 0.0; 0.0 0.0]
end
