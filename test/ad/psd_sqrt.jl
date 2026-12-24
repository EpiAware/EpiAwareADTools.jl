# `psd_sqrt` of awkward matrices written from parameters, with gradients on
# every backend.

@testitem "psd_sqrt gradients of awkward matrices" tags = [
    :ad, :forwarddiff, :reversediff_tape, :reversediff_compiled,
    :mooncake_reverse, :mooncake_forward, :enzyme_reverse, :enzyme_forward,
] begin
    using EpiAwareADTools: psd_sqrt
    using ADTypes, ForwardDiff, ReverseDiff, Enzyme, Mooncake
    import DifferentiationInterface as DI

    backends = (
        AutoForwardDiff(), AutoReverseDiff(),
        AutoReverseDiff(; compile = true),
        AutoMooncake(; config = nothing),
        AutoMooncakeForward(; config = nothing),
        AutoEnzyme(; mode = Enzyme.Reverse, function_annotation = Enzyme.Const),
        AutoEnzyme(; mode = Enzyme.Forward, function_annotation = Enzyme.Const),
    )
    weights = [1.0 2.0 3.0; 4.0 5.0 6.0; 7.0 8.0 9.0]
    cases = (
        # Rank deficient: the second column of the root is zero.
        (
            θ -> [θ[1] 0.0; θ[2] 0.0; θ[3] θ[4]] *
                [θ[1] θ[2] θ[3]; 0.0 0.0 θ[4]],
            [1.3, 0.7, -0.4, 0.9],
        ),
        # Equal variances, so two eigenvalues are repeated.
        (θ -> [θ[1] θ[2] θ[2]; θ[2] θ[1] θ[2]; θ[2] θ[2] θ[1]], [2.0, 0.5]),
        (θ -> [θ[1] 0.0 0.0; 0.0 θ[1] 0.0; 0.0 0.0 θ[1]], [2.0]),
        # Standard deviations nine orders of magnitude apart.
        (
            θ -> [
                θ[1]^2 1.0e-5 * θ[1] * θ[2] 1.0e-9 * θ[1] * θ[3]
                1.0e-5 * θ[1] * θ[2] 1.0e-10 * θ[4]^2 1.0e-14 * θ[2] * θ[3]
                1.0e-9 * θ[1] * θ[3] 1.0e-14 * θ[2] * θ[3] 1.0e-18 * θ[5]^2
            ],
            [1.0, 0.3, 0.2, 1.1, 0.8],
        ),
    )
    for (Σ, θ) in cases
        f(p) = sum(weights[1:size(Σ(p), 1), 1:size(Σ(p), 1)] .* psd_sqrt(Σ(p)))
        want = map(eachindex(θ)) do i
            h = 1.0e-6 .* (eachindex(θ) .== i)
            (f(θ .+ h) - f(θ .- h)) / 2.0e-6
        end
        for backend in backends
            @test DI.gradient(f, backend, θ) ≈ want rtol = 1.0e-5
        end
    end

    # All zeros: a zero root, with no derivative.
    zero_matrix(θ) = sum(psd_sqrt([0.0 * θ[1] 0.0; 0.0 0.0 * θ[1]]))
    for backend in backends
        @test DI.gradient(zero_matrix, backend, [1.0]) == [0.0]
    end
end
