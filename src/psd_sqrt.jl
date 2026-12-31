@doc raw"""
    psd_sqrt(Σ)

The lower triangular square root ``S`` of a positive semi-definite matrix
`Σ`, ``S S^\top = \Sigma``: its Cholesky factor, in the given order, with a
zero column wherever a variable is a linear combination of those before it.

Unlike `cholesky`, it handles a singular `Σ`, such as the filtered covariance
of a state that is observed exactly. A pivot counts as zero when it is below
``\sqrt{\varepsilon}`` times the variance of its own variable, so variables on
very different scales are all kept. The order never changes, so ``S`` is a
smooth function of `Σ` wherever the rank does not change. The reverse and
forward rules hold the rank of the primal fixed.

With nearly duplicate variables the relative error in ``S S^\top`` is around
``10^{-4}``, and can reach a few percent when several are nearly duplicates.

`Σ` is read as `(Σ + Σ') / 2`. A `Σ` with an entry that is not finite, or one
that is not positive semi-definite to within rounding, is an `ArgumentError`.

Reactant can compile it.
The pivot tests cannot branch on traced values, so there a matrix that would be
an `ArgumentError` gives a matrix of `NaN`.
So can a nearly singular matrix that is accepted otherwise.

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
psd_sqrt(Σ::AbstractMatrix) = first(_psd_factor(Σ))

# The factor and the columns of it that are not zero.
function _psd_factor(Σ)
    n = LinearAlgebra.checksquare(Σ)
    T = float(eltype(Σ))
    P = float(typeof(primal(zero(T))))
    ε = sqrt(eps(P))
    all(v -> isfinite(primal(v)), Σ) ||
        _not_psd("has entries that are not finite")
    vmax = maximum(i -> abs(primal(Σ[i, i])), 1:n; init = zero(P))
    L = zeros(T, n, n)
    kept = Int[]
    # Set by a pivot or residual that rounding alone would not give.
    doubtful = false
    for j in 1:n
        d = Σ[j, j] - sum(k -> abs2(L[j, k]), 1:(j - 1); init = zero(T))
        variance = max(primal(Σ[j, j]), zero(P))
        doubtful |= primal(d) < -10n * eps(P) * variance
        keep = primal(d) > ε * variance
        keep && (push!(kept, j); L[j, j] = sqrt(d))
        for i in (j + 1):n
            r = (Σ[i, j] + Σ[j, i]) / 2 -
                sum(k -> L[i, k] * L[j, k], 1:(j - 1); init = zero(T))
            if keep
                L[i, j] = r / L[j, j]
            else
                # Cauchy-Schwarz bounds what is left beside a zero pivot.
                bound = ε * variance * max(primal(Σ[i, i]), zero(P))
                doubtful |= abs2(primal(r)) > bound
            end
        end
    end
    doubtful && !_is_psd(Σ, vmax) && _not_psd("is not positive semi-definite")
    return L, kept
end

# Rounding in an unpivoted factor can leave a clearly negative pivot for a
# valid matrix with nearly dependent variables, so the doubt is settled by the
# smallest eigenvalue of the matrix scaled to unit variances. A variance at
# rounding level is scaled by that level instead, and one that far below zero,
# relative to the largest, is read as zero.
function _is_psd(Σ, vmax)
    n = size(Σ, 1)
    P = typeof(vmax)
    floor = max(n * eps(P) * vmax, floatmin(P))
    s = [sqrt(max(primal(Σ[i, i]), floor)) for i in 1:n]
    C = [
        Float64((primal(Σ[i, j]) + primal(Σ[j, i])) / 2 / s[i] / s[j])
            for i in 1:n, j in 1:n
    ]
    for i in 1:n
        -sqrt(eps(P)) * vmax <= primal(Σ[i, i]) < 0 && (C[i, i] = 0.0)
    end
    all(isfinite, C) || return false
    return LinearAlgebra.eigmin(LinearAlgebra.Symmetric(C)) >= -sqrt(eps(P))
end

@noinline _not_psd(why) = throw(ArgumentError("psd_sqrt: the matrix $why"))

# `tril(X)` with its diagonal halved.
_half_tril(X) = [
    i > j ? X[i, j] : i == j ? X[i, j] / 2 : zero(eltype(X))
        for i in axes(X, 1), j in axes(X, 2)
]

# The rules work with the kept variables first, where the factor's leading
# block is square and full rank. `p` puts them there.
function _psd_blocks(Σ)
    L, kept = _psd_factor(Σ)
    n = size(Σ, 1)
    r = length(kept)
    p = vcat(kept, setdiff(1:n, kept))
    return L[kept, kept], L[p[(r + 1):n], kept], p, kept, r, n
end

# The tangent of `psd_sqrt` at `Σ` along the symmetric `ΔΣ`.
function _psd_sqrt_pushforward(Σ, ΔΣ)
    L11, L21, p, kept, r, n = _psd_blocks(Σ)
    ΔA = ((ΔΣ + ΔΣ') / 2)[p, p]
    ΔL11 = L11 * _half_tril(L11 \ ΔA[1:r, 1:r] / L11')
    ΔL21 = (ΔA[(r + 1):n, 1:r] - L21 * ΔL11') / L11'
    ΔS = zeros(promote_type(eltype(ΔL11), eltype(Σ)), n, n)
    ΔS[kept, kept] = ΔL11
    ΔS[p[(r + 1):n], kept] = ΔL21
    return ΔS
end

# The cotangent of `Σ` from the cotangent `S̄` of `psd_sqrt(Σ)`, symmetric.
function _psd_sqrt_pullback(Σ, S̄)
    L11, L21, p, kept, r, n = _psd_blocks(Σ)
    S̄21 = S̄[p[(r + 1):n], kept]
    L̄11 = S̄[kept, kept] - L11' \ (S̄21' * L21)
    Ā21 = S̄21 / L11
    X = L11' \ _half_tril(L11' * tril(L̄11)) / L11
    Ā11 = (X + X') / 2
    Ā = zeros(promote_type(eltype(Ā11), eltype(Σ)), n, n)
    Ā[1:r, 1:r] = Ā11
    Ā[(r + 1):n, 1:r] = Ā21 / 2
    Ā[1:r, (r + 1):n] = Ā21' / 2
    q = invperm(p)
    return Ā[q, q]
end
