@testitem "psd_sqrt is a square root with matching rules" begin
    using EpiAwareADTools: psd_sqrt, _psd_sqrt_pushforward, _psd_sqrt_pullback,
        _psd_factor
    using LinearAlgebra: cholesky, Symmetric

    # A positive definite matrix gives the factor of `cholesky`.
    A = [4.0 2.0 0.4; 2.0 3.0 0.5; 0.4 0.5 2.0]
    S = psd_sqrt(A)
    @test S ≈ cholesky(Symmetric(A)).L

    # Along a path that keeps the rank, the forward rule matches central
    # differences and the reverse rule is its adjoint.
    for (n, r) in ((3, 3), (4, 3), (5, 2))
        B = [i + 0.3 * sin(i + 2j) for i in 1:n, j in 1:r]
        C = [cos(2i - j) for i in 1:n, j in 1:r]
        Σ(t) = (B + t * C) * permutedims(B + t * C)
        ΔΣ = B * permutedims(C) + C * permutedims(B)
        @test psd_sqrt(Σ(0)) * permutedims(psd_sqrt(Σ(0))) ≈ Σ(0)
        h = 1.0e-6
        @test allequal(last(_psd_factor(Σ(t))) for t in (-h, 0.0, h))
        fd = (psd_sqrt(Σ(h)) - psd_sqrt(Σ(-h))) / (2h)
        jv = _psd_sqrt_pushforward(Σ(0), ΔΣ)
        @test maximum(abs.(fd - jv)) < 1.0e-6
        W = [0.1 * i - 0.3 * j for i in 1:n, j in 1:n]
        @test sum(_psd_sqrt_pullback(Σ(0), W) .* ΔΣ) ≈ sum(W .* jv)
    end
end

@testitem "psd_sqrt keeps a fixed order" begin
    using EpiAwareADTools: psd_sqrt
    using LinearAlgebra: Diagonal, istril

    # Two equal variances, and a perturbation on either side of them.
    Σ(t) = [1.0 0.3; 0.3 1.0 + t]
    S = psd_sqrt(Σ(0.0))
    @test istril(S)
    for t in (-6.0e-12, 6.0e-12)
        @test psd_sqrt(Σ(t)) ≈ S atol = 1.0e-10
    end

    # A singular covariance, and small changes on either side of it.
    B = [1.0 0.0; 2.0 0.0; 0.5 1.0]
    for t in (-6.0e-12, 0.0, 6.0e-12)
        A = B * permutedims(B) * (1 + t)
        R = psd_sqrt(A)
        @test R * permutedims(R) ≈ A
        @test all(iszero, R[:, 2])
    end

    # Variances on very different scales are all kept.
    D = Diagonal([1.0, 1.0e-9, 1.0e-18])
    @test psd_sqrt(Matrix(D)) ≈ sqrt.(D)
    @test psd_sqrt([1.0 0.0; 0.0 0.0]) == [1.0 0.0; 0.0 0.0]
    @test psd_sqrt(zeros(0, 0)) == zeros(0, 0)

    for bad in (
            [NaN 0.0; 0.0 1.0], [1.0 Inf; Inf 1.0], [1.0 2.0; 2.0 1.0],
            [0.0 1.0; 1.0 0.0], [1.0 0.0; 0.0 -1.0],
        )
        @test_throws ArgumentError psd_sqrt(bad)
    end
end

@testitem "psd_sqrt tells nearly duplicate variables from bad matrices" begin
    using EpiAwareADTools: psd_sqrt
    using LinearAlgebra: diag

    # Valid matrices with several nearly duplicate variables on mixed scales,
    # where rounding leaves negative pivots.
    for seed in 1:400, n in (3, 5, 8)
        r = 1 + mod(seed, n)
        B = [sin(seed * i + 7j + i * j) for i in 1:n, j in 1:r]
        B .*= [10.0^(mod(seed * i, 9) - 5) for i in 1:n]
        for (a, b) in ((1, 2), (2, n), (1, 3))
            gap = 10.0^-(2 + mod(seed + b, 12))
            B[b, :] = B[a, :] .+ gap .* B[b, :]
        end
        Σ = B * permutedims(B)
        S = psd_sqrt(Σ)
        d = sqrt.(diag(Σ))
        @test maximum(abs.(S * permutedims(S) - Σ) ./ (d * d')) < 0.05
    end

    # Not positive semi-definite, including among small variances only.
    for bad in (
            [1.0 0.0 0.0; 0.0 1.0e-12 2.0e-12; 0.0 2.0e-12 1.0e-12],
            [1.0 1.001; 1.001 1.0],
            [1.0 0.0; 0.0 -1.0e-6],
            [4.0 0.0 1.0; 0.0 0.0 1.0; 1.0 1.0 1.0],
        )
        @test_throws ArgumentError psd_sqrt(bad)
    end
    # A variance that rounding has left just below zero.
    @test psd_sqrt([1.0 0.0; 0.0 -1.0e-17]) == [1.0 0.0; 0.0 0.0]
end
