# Value-level tests for the matrix exponentials. Gradient coverage lives in the
# `matrix_exp` scenarios under `test/ADFixtures`.

@testitem "matrix_exp agrees with LinearAlgebra.exp" begin
    using EpiAwareADTools: matrix_exp
    using LinearAlgebra

    A = [-1.2 0.7 0.1; 0.3 -0.9 0.2; 0.0 0.5 -0.4]
    @test matrix_exp(A) ≈ exp(A) rtol = 1.0e-13
    @test matrix_exp(8 .* A) ≈ exp(8 .* A) rtol = 1.0e-10
    @test matrix_exp(zeros(3, 3)) == Matrix{Float64}(I, 3, 3)
    @test matrix_exp([0.0 1.0; 0.0 0.0]) ≈ [1.0 1.0; 0.0 1.0]
    @test matrix_exp(Float32.(A)) isa Matrix{Float64}
end

@testitem "matrix_expm1 keeps relative precision for a small matrix" begin
    using EpiAwareADTools: matrix_exp
    using LinearAlgebra

    A = [-1.2 0.7 0.1; 0.3 -0.9 0.2; 0.0 0.5 -0.4]
    @test EpiAwareADTools.matrix_expm1(A) ≈ exp(A) - I atol = 1.0e-13

    # For a tiny matrix `exp(A) - I` is `A` to first order; subtracting the
    # identity loses every digit, `matrix_expm1` does not.
    t = 1.0e-9
    @test EpiAwareADTools.matrix_expm1(t .* A) ≈ t .* A rtol = 1.0e-8
end

@testitem "matrix_exp_frechet is the directional derivative and its adjoint" begin
    using EpiAwareADTools: matrix_exp
    using LinearAlgebra

    A = [-1.2 0.7 0.1; 0.3 -0.9 0.2; 0.0 0.5 -0.4]
    E = [0.1 0.2 0.0; 0.0 0.3 0.1; 0.2 0.0 0.1]
    h = 1.0e-6
    fd = (exp(A + h * E) - exp(A - h * E)) / 2h
    @test EpiAwareADTools.matrix_exp_frechet(A, E) ≈ fd atol = 1.0e-8

    # <Y, L(A, E)> = <L(A', Y), E>.
    Y = [0.3 -0.1 0.2; 0.4 0.0 -0.2; 0.1 0.1 0.5]
    lhs = dot(Y, EpiAwareADTools.matrix_exp_frechet(A, E))
    rhs = dot(EpiAwareADTools.matrix_exp_frechet(A', Y), E)
    @test lhs ≈ rhs rtol = 1.0e-12
end

@testitem "matrix_exp and matrix_exp_frechet handle extreme inputs" begin
    using EpiAwareADTools: matrix_exp

    # A norm above 2^62 must not overflow the squaring count.
    @test matrix_exp([-1.0e19 0.0; 0.0 0.0]) ≈
        [0.0 0.0; 0.0 1.0] atol = 1.0e-12

    # The derivative is linear in the direction, however large it is.
    A = [-1.2 0.7; 0.3 -0.9]
    E = [0.1 0.2; 0.0 0.3]
    frechet = EpiAwareADTools.matrix_exp_frechet
    L = frechet(A, E)
    @test frechet(A, 1.0e8 .* E) ≈ 1.0e8 .* L rtol = 1.0e-12
    @test frechet(A, 1.0e20 .* E) ≈ 1.0e20 .* L rtol = 1.0e-12
    @test frechet(A, zeros(2, 2)) == zeros(2, 2)

    @test_throws DimensionMismatch matrix_exp(zeros(2, 3))
    @test_throws DomainError matrix_exp([NaN 0.0; 0.0 0.0])
end

@testitem "matrix_exp keeps a small entry accurate when the series stops early" begin
    using EpiAwareADTools: matrix_exp
    using LinearAlgebra

    # The (1, 2) entry is of order 1e-9, so an absolute stop would truncate it.
    A = [-1.0 1.0e-9 0.0; 0.0 -2.0 1.0e-9; 0.0 0.0 -0.5]
    @test matrix_exp(A) ≈ exp(A) rtol = 1.0e-12
    @test EpiAwareADTools.matrix_expm1(A) ≈ exp(A) - I atol = 1.0e-13
end

@testitem "matrix_exp_scaled returns exp(A) as a scaled pair" begin
    using EpiAwareADTools: matrix_exp, matrix_exp_scaled

    A = [-0.4 0.3 0.1; 0.2 -0.9 0.5; 0.0 0.1 -0.3]
    for t in (0.5, 8.0, 60.0)
        E, logscale = matrix_exp_scaled(t .* A)
        @test E .* exp(logscale) ≈ matrix_exp(t .* A) rtol = 1.0e-10
    end

    E, logscale = matrix_exp_scaled(0.1 .* A)
    @test iszero(logscale)
    @test E == matrix_exp(0.1 .* A)

    # exp(A) underflows to zero here, the pair keeps its entries.
    E, logscale = matrix_exp_scaled([-1.0e3 0.0; 0.0 -2.0e3])
    @test maximum(abs, E) == 1
    @test logscale ≈ -1.0e3
    @test E[2, 2] == 0
    @test E[1, 1] == 1
    @test_throws DimensionMismatch matrix_exp_scaled(zeros(2, 3))
end

@testitem "matrix_exp_scaled has a pullback for both of its parts" begin
    using EpiAwareADTools: matrix_exp_scaled, _exp_scaled_packed,
        _exp_scaled_pullback
    using ForwardDiff

    A = [-0.4 0.3 0.1; 0.2 -0.9 0.5; 0.0 0.1 -0.3]
    Ē = [0.3 -0.2 0.5; 0.1 0.7 -0.4; 0.2 0.0 0.6]
    l̄ = 1.3
    # Without squaring, with it, and with `exp(A)` underflowed.
    for B in (A, 30 .* A, A .* 500 .- [800.0 0 0; 0 800 0; 0 0 800])
        y = _exp_scaled_packed(B)
        E, logscale = reshape(y[1:9], 3, 3), y[10]
        @test (E, logscale) == matrix_exp_scaled(B)
        want = ForwardDiff.gradient(B) do X
            F, l = matrix_exp_scaled(X)
            return sum(Ē .* F) + l̄ * l
        end
        @test _exp_scaled_pullback(B, E, logscale, Ē, l̄) ≈ want rtol = 1.0e-9
        # A cotangent of zero.
        @test iszero(
            _exp_scaled_pullback(B, E, logscale, zero(Ē), 0.0)
        )
    end
end

@testitem "matrix_exp_frechet in a direction that is not finite" begin
    using EpiAwareADTools: matrix_exp_frechet, matrix_exp

    A = [-1.0 0.0; 1.0 0.0]
    for bad in (Inf, -Inf, NaN)
        @test all(isnan, matrix_exp_frechet(A, [1.0 bad; 0.0 0.0]))
    end
    # A matrix that is not finite is still an error.
    @test_throws DomainError matrix_exp([Inf 0.0; 0.0 0.0])
    @test_throws DomainError matrix_exp_frechet([Inf 0.0; 0.0 0.0], A)
end

@testitem "matrix_exp keeps a slow rate beside a much faster one" begin
    using EpiAwareADTools, Distributions, LinearAlgebra
    using EpiAwareADTools: matrix_exp, matrix_exp_scaled

    # Two fast stages with mean `l` in total, then three slow ones. For a small
    # `l` they only delay a `Gamma(3, m)` by `l`.
    m = 0.7312345
    function generator(l)
        a, s = 2 / l, 1 / m
        return Matrix(
            Bidiagonal([-a, -a, -s, -s, -s], [a, a, s, s], :U)
        )
    end
    w = [0.0, 0.0, 0.0, 0.0, 1 / m]
    for l in (1.0e-7, 1.0e-10, 1.0e-15, 1.0e-20), t in (0.05, 4.1, 43.7)
        right = logpdf(Gamma(3, m), t - l)
        E, logscale = matrix_exp_scaled(generator(l) .* t)
        @test log(dot(E[1, :], w)) + logscale ≈ right atol = 1.0e-11
        @test log(dot(matrix_exp(generator(l) .* t)[1, :], w)) ≈
            right atol = 1.0e-11
    end

    # A state that never leaves has no rate of its own.
    E = matrix_exp([-1.0e8 1.0e8 0.0; 0.0 -1.0 1.0; 0.0 0.0 0.0])
    @test E[1, 2] ≈ exp(-1.0) rtol = 1.0e-7
    @test E[1, 3] ≈ -expm1(-1.0) rtol = 1.0e-7
    @test sum(E[1, :]) ≈ 1
end
