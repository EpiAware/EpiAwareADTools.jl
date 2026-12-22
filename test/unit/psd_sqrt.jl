@testitem "psd_sqrt is a square root with matching rules" begin
    using EpiAwareADTools: psd_sqrt, _psd_sqrt_pushforward, _psd_sqrt_pullback,
        _pivoted_factor
    using LinearAlgebra: cholesky, Symmetric

    # A positive definite matrix gives the same factor as `cholesky` up to
    # the order of its columns.
    A = [4.0 2.0 0.4; 2.0 3.0 0.5; 0.4 0.5 2.0]
    S = psd_sqrt(A)
    @test S * permutedims(S) ≈ A

    # Along a path that keeps the rank and the pivot order, the forward rule
    # matches central differences and the reverse rule is its adjoint. The
    # rows of `B` have distinct scales, so the pivots are far from ties.
    for (n, r) in ((3, 3), (4, 3), (5, 2))
        B = [i + 0.3 * sin(i + 2j) for i in 1:n, j in 1:r]
        C = [cos(2i - j) for i in 1:n, j in 1:r]
        Σ(t) = (B + t * C) * permutedims(B + t * C)
        ΔΣ = B * permutedims(C) + C * permutedims(B)
        @test psd_sqrt(Σ(0)) * permutedims(psd_sqrt(Σ(0))) ≈ Σ(0)
        h = 1.0e-6
        pivots = [_pivoted_factor(Σ(t))[2:3] for t in (-h, 0.0, h)]
        @test allequal(pivots)
        fd = (psd_sqrt(Σ(h)) - psd_sqrt(Σ(-h))) / (2h)
        jv = _psd_sqrt_pushforward(Σ(0), ΔΣ)
        @test maximum(abs.(fd - jv)) < 1.0e-6
        W = [0.1 * i - 0.3 * j for i in 1:n, j in 1:n]
        @test sum(_psd_sqrt_pullback(Σ(0), W) .* ΔΣ) ≈ sum(W .* jv)
    end
end

@testitem "psd_sqrt's LAPACK factor matches the generic one" begin
    using EpiAwareADTools: _pivoted_cholesky
    using LinearAlgebra: tril, triu

    # BLAS element types call `LAPACK.pstrf!` directly; any other matrix
    # goes through `cholesky`. Both give the same factor, pivots and rank.
    B = [i + 0.3 * sin(i + 2j) for i in 1:4, j in 1:2]
    for Σ in ([4.0 2.0 0.4; 2.0 3.0 0.5; 0.4 0.5 2.0], B * permutedims(B))
        U, p, r = _pivoted_cholesky(Σ, 1.0e-10)
        Ug, pg, rg = _pivoted_cholesky(big.(Σ), 1.0e-10)
        @test p == pg
        @test r == rg
        @test triu(U)[1:r, :] ≈ Ug[1:r, :]
    end
end
