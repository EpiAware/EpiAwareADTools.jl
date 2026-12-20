# The matrix exponential, written with plain `*` and `+` so it runs on
# ForwardDiff duals and ReverseDiff tracked values, which `LinearAlgebra.exp`
# cannot. The derivative rules live in the ChainRulesCore, Enzyme, Mooncake
# and ReverseDiff extensions and share `matrix_exp_frechet`.

# The series stops when every entry of the next term is below machine precision
# relative to the matching entry of the running sum, not on an absolute
# tolerance: a small entry of `exp(A)` (a density at a short time) needs its
# higher-order terms to keep its relative precision. The scaled norm is at most
# one, so 30 terms are always enough.
const _TAYLOR_TERMS = 30

function _converged(term, total)
    return all(eachindex(total)) do i
        abs(primal(term[i])) <= eps() * abs(primal(total[i]))
    end
end

# `A / 2^s` with `s` the smallest power that brings the infinity norm to at most
# one. `primal` keeps the choice of `s` off the AD path.
function _scale_for_series(A::AbstractMatrix)
    size(A, 1) == size(A, 2) ||
        throw(DimensionMismatch("matrix must be square"))
    nrm = primal(maximum(sum(abs, A; dims = 2)))
    isfinite(nrm) || throw(DomainError(nrm, "matrix entries must be finite"))
    s = max(0, ceil(Int, log2(nrm + eps())))
    return A ./ 2.0^s, s
end

function _identity(::Type{T}, n::Int) where {T}
    return [i == j ? one(T) : zero(T) for i in 1:n, j in 1:n]
end

@doc """
    matrix_exp(A)

The matrix exponential `exp(A)` of a square real matrix, by scaling and
squaring with a Taylor inner series.

It uses only `*` and `+`, so it runs on ForwardDiff duals and ReverseDiff
tracked values, which `LinearAlgebra.exp` has no method for. Reverse-mode and
forward-mode rules for ChainRulesCore, Enzyme, Mooncake and ReverseDiff
differentiate the exponential itself through [`matrix_exp_frechet`](@ref), not
the scaling loop.

# Examples
```jldoctest
julia> using EpiAwareADTools: matrix_exp

julia> matrix_exp([0.0 1.0; 0.0 0.0])
2×2 Matrix{Float64}:
 1.0  1.0
 0.0  1.0
```
"""
function matrix_exp(A::AbstractMatrix{<:Real})
    B, s = _scale_for_series(A)
    T = promote_type(eltype(B), Float64)
    E = _identity(T, size(A, 1))
    term = copy(E)
    for k in 1:_TAYLOR_TERMS
        term = (term * B) ./ k
        E = E .+ term
        _converged(term, E) && break
    end
    for _ in 1:s
        E = E * E
    end
    return E
end

@doc """
    matrix_exp_scaled(A)

`exp(A)` as a pair `(E, logscale)` with `exp(A) = E * exp(logscale)`.

The squarings of [`matrix_exp`](@ref) run on `E` with each result divided by
its largest entry, and the logarithm of that entry is added to `logscale`.
A large time then does not underflow before the caller takes a logarithm.
When `A` has an infinity norm of at most one there is no squaring, `logscale`
is zero and `E` is `matrix_exp(A)`.
It is built from `matrix_exp`, `*` and `log`, so it takes its derivatives from
the rules of `matrix_exp` on every backend.

# Examples
```jldoctest
julia> using EpiAwareADTools: matrix_exp_scaled

julia> E, logscale = matrix_exp_scaled([-200.0 0.0; 0.0 -100.0]);

julia> round(logscale; digits = 1)
-100.0

julia> E
2×2 Matrix{Float64}:
 3.72008e-44  0.0
 0.0          1.0
```
"""
function matrix_exp_scaled(A::AbstractMatrix{<:Real})
    B, s = _scale_for_series(A)
    E = matrix_exp(B)
    logscale = zero(eltype(E))
    for _ in 1:s
        E = E * E
        c = maximum(abs, E)
        E = E ./ c
        logscale = 2 * logscale + log(c)
    end
    return E, logscale
end

@doc """
    matrix_expm1(A)

`exp(A) - I` without the cancellation of subtracting the identity.

The Taylor series starts at the linear term, and each squaring uses
`expm1(2B) = 2 expm1(B) + expm1(B)^2`. This keeps the left tail of a
phase-type CDF accurate, where `matrix_exp(A) - I` loses every digit. Its
derivative equals that of [`matrix_exp`](@ref).

# Examples
```jldoctest
julia> using EpiAwareADTools

julia> EpiAwareADTools.matrix_expm1([0.0 1.0; 0.0 0.0])
2×2 Matrix{Float64}:
 0.0  1.0
 0.0  0.0
```
"""
function matrix_expm1(A::AbstractMatrix{<:Real})
    B, s = _scale_for_series(A)
    T = promote_type(eltype(B), Float64)
    M = zeros(T, size(A))
    term = _identity(T, size(A, 1))
    for k in 1:_TAYLOR_TERMS
        term = (term * B) ./ k
        M = M .+ term
        _converged(term, M) && break
    end
    for _ in 1:s
        M = 2 .* M .+ M * M
    end
    return M
end

@doc """
    matrix_exp_frechet(A, E)

The Fréchet derivative of [`matrix_exp`](@ref) at `A` in the direction `E`: the
upper-right block of `exp([A E; 0 A])`.

With `A'` and a cotangent `Ȳ` it is the adjoint, so one routine gives both the
forward and the reverse rule. The derivative is linear in `E`, so `E` is
divided by its largest entry before the exponential and multiplied back after.
That keeps a very large direction or cotangent from forcing extra squarings.

# Examples
```jldoctest
julia> using EpiAwareADTools

julia> EpiAwareADTools.matrix_exp_frechet([0.0 0.0; 0.0 0.0], [1.0 2.0; 3.0 4.0])
2×2 Matrix{Float64}:
 1.0  2.0
 3.0  4.0
```
"""
function matrix_exp_frechet(
        A::AbstractMatrix{<:Real}, E::AbstractMatrix{<:Real}
    )
    n = size(A, 1)
    c = primal(maximum(abs, E))
    iszero(c) && return zeros(promote_type(eltype(A), eltype(E), Float64), n, n)
    block = matrix_exp([A E ./ c; zero(A) A])
    return c .* block[1:n, (n + 1):(2n)]
end
