@doc raw"""
    psd_sqrt(Σ)

A square root ``S`` of the positive semi-definite matrix `Σ`,
``S S^\top = \Sigma``: the pivoted Cholesky factor of `Σ` put back in the
original order.

Unlike `cholesky`, it handles a singular `Σ`, such as the filtered
covariance of a state that is observed exactly. Pivoted Cholesky calls
LAPACK's `pstrf`, which Enzyme and Mooncake cannot differentiate, so each
backend gets a rule. The rules hold the pivot order and the numerical rank
of the primal fixed and differentiate the factor of the leading full-rank
block, which is the derivative wherever the rank does not change.

Stands in for a pivoted Cholesky rule in LinearAlgebra's AD support; delete
it once Enzyme and Mooncake differentiate `cholesky(::Symmetric,
RowMaximum())` directly.

# Arguments
- `Σ`: a symmetric positive semi-definite matrix.

# Examples
```jldoctest
using EpiAwareADTools: psd_sqrt
Σ = [1.0 1.0; 1.0 1.0]
S = psd_sqrt(Σ)
S * S' ≈ Σ

# output

true
```
"""
function psd_sqrt(Σ::AbstractMatrix)
    L, p, r = _pivoted_factor(Σ)
    return L[invperm(p), :]
end

# The pivoted Cholesky factor with the columns past the numerical rank set
# to zero, the pivot order and the rank. The rank counts pivots above
# `√ε` times the largest variance, so a pivot at round-off level, which
# would put a near-zero diagonal into the rules, is left out.
function _pivoted_factor(Σ)
    tol = sqrt(eps(float(real(eltype(Σ))))) *
        maximum(i -> abs(Σ[i, i]), axes(Σ, 1))
    U, p, r = _pivoted_cholesky(Σ, tol)
    n = size(Σ, 1)
    L = [j <= r && j <= i ? U[j, i] : zero(eltype(U)) for i in 1:n, j in 1:n]
    return L, p, r
end

# The upper pivoted Cholesky factor, its pivots and its rank. For real BLAS
# element types this calls LAPACK directly, because building a
# `CholeskyPivoted` trips an Enzyme compiler error
# (`retrieve_ir_for_inlining`) once SentinelArrays is loaded, as DataFrames
# does, even though `psd_sqrt` has a rule.
function _pivoted_cholesky(Σ::StridedMatrix{<:Union{Float32, Float64}}, tol)
    U, p, r, _ = LAPACK.pstrf!('U', copy(Σ), tol)
    return U, p, r
end
function _pivoted_cholesky(Σ, tol)
    C = cholesky(Symmetric(Σ), RowMaximum(); tol, check = false)
    return C.U, C.p, C.rank
end

# `tril(X)` with its diagonal halved.
_half_tril(X) = [
    i > j ? X[i, j] : i == j ? X[i, j] / 2 : zero(eltype(X))
        for i in axes(X, 1), j in axes(X, 2)
]

# The tangent of `psd_sqrt` at `Σ` along the symmetric `ΔΣ`.
function _psd_sqrt_pushforward(Σ, ΔΣ)
    L, p, r = _pivoted_factor(Σ)
    n = size(Σ, 1)
    ΔA = ((ΔΣ + ΔΣ') / 2)[p, p]
    L11 = L[1:r, 1:r]
    L21 = L[(r + 1):n, 1:r]
    ΔL11 = L11 * _half_tril(L11 \ ΔA[1:r, 1:r] / L11')
    ΔL21 = (ΔA[(r + 1):n, 1:r] - L21 * ΔL11') / L11'
    ΔL = zeros(promote_type(eltype(ΔL11), eltype(Σ)), n, n)
    ΔL[1:r, 1:r] = ΔL11
    ΔL[(r + 1):n, 1:r] = ΔL21
    return ΔL[invperm(p), :]
end

# The cotangent of `Σ` from the cotangent `S̄` of `psd_sqrt(Σ)`, symmetric.
function _psd_sqrt_pullback(Σ, S̄)
    L, p, r = _pivoted_factor(Σ)
    n = size(Σ, 1)
    L̄ = S̄[p, :]
    L11 = L[1:r, 1:r]
    L21 = L[(r + 1):n, 1:r]
    L̄11 = L̄[1:r, 1:r] - L11' \ (L̄[(r + 1):n, 1:r]' * L21)
    Ā21 = L̄[(r + 1):n, 1:r] / L11
    X = L11' \ _half_tril(L11' * tril(L̄11)) / L11
    Ā11 = (X + X') / 2
    Ā = zeros(promote_type(eltype(Ā11), eltype(Σ)), n, n)
    Ā[1:r, 1:r] = Ā11
    Ā[(r + 1):n, 1:r] = Ā21 / 2
    Ā[1:r, (r + 1):n] = Ā21' / 2
    q = invperm(p)
    return Ā[q, q]
end
