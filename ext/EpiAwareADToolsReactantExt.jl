module EpiAwareADToolsReactantExt

using EpiAwareADTools: EpiAwareADTools
using LinearAlgebra: LinearAlgebra, diag
using Reactant: Reactant, TracedRNumber, @allowscalar

# Traced values cannot steer a branch, so this takes every column and picks
# with `ifelse`, and marks a bad matrix with `NaN` in place of an error.
function EpiAwareADTools.psd_sqrt(
        Σ::AbstractMatrix{<:TracedRNumber{T}}
    ) where {T}
    n = LinearAlgebra.checksquare(Σ)
    ε = sqrt(eps(float(T)))
    A = (Σ .+ permutedims(Σ)) ./ 2
    L = zero(A)
    n == 0 && return L
    variances = max.(diag(A), zero(T))
    vmax = maximum(abs.(diag(A)))
    bad = !all(isfinite.(Σ))
    for j in 1:n
        d, variance = @allowscalar (A[j, j], variances[j])
        keep = d > ε * variance
        bad |= d < -ε * ifelse(variance > 0, variance, vmax)
        column = @allowscalar A[:, j]
        below = collect(1:n) .> j
        # Cauchy-Schwarz bounds what is left beside a zero pivot.
        left = abs2.(column) .> ε .* variance .* variances
        bad |= !keep & any(below .& left)
        root = sqrt(ifelse(keep, d, one(d)))
        taken = keep .& (collect(1:n) .>= j)
        factor = ifelse.(taken, column ./ root, zero(T))
        @allowscalar L[:, j] = factor
        A = A .- factor .* permutedims(factor)
    end
    return L .* ifelse(bad, T(NaN), one(T))
end

end
