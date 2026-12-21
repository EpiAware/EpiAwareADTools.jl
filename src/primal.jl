@doc """
Strip any AD wrapper (ForwardDiff `Dual`, ReverseDiff `TrackedReal`,
Enzyme/Mooncake duals) from a scalar, returning its underlying primal value.

A plain real is returned unchanged, so a non-AD call keeps its own float type.
The backend extensions add the methods that unwrap a ForwardDiff `Dual` or a
ReverseDiff `TrackedReal`, and mark `primal` as having no derivative for
ChainRulesCore, Enzyme and Mooncake. Use it to keep a non-differentiable
hyperparameter, such as a quadrature window endpoint, off the AD path.

Containers strip elementwise and recursively. A `Tuple` covers the nested
parameter tuples that `params` returns for a composite distribution, and an
`AbstractArray` covers a vector of values such as integration nodes and returns
a new array. `Nothing` passes through, so the absent bound of a one-sided
`truncated` or `censored` distribution strips alongside the numeric ones.

# Arguments
- `x`: the value to strip; a plain real is returned unchanged, a tuple or array
  is stripped elementwise into a new container of the same shape.

# Examples
```jldoctest
julia> using EpiAwareADTools: primal

julia> primal(3.0), primal(((1.0, 2.0), 3.0)), primal([1.0, 2.0])
(3.0, ((1.0, 2.0), 3.0), [1.0, 2.0])
```
"""
primal(x::Real) = x

primal(t::Tuple) = map(primal, t)

primal(a::AbstractArray) = map(primal, a)

primal(::Nothing) = nothing

@doc """
Rebuild a distribution with its parameters stripped to their primal values via
the type's positional constructor.

Mapping [`primal`](@ref) over `params(d)` and calling the type's constructor
rebuilds the distribution with plain parameters. The original distribution has
already validated them, so `check_args` is not passed. A downstream package can
then evaluate a non-differentiable quantity, such as a quadrature window
quantile, without live `Dual` or `TrackedReal` parameters flowing into it.

`Truncated` and `Censored` flatten the inner distribution's parameters and
append their own, so they cannot round-trip through the positional constructor.
Each has its own method that rebuilds the inner distribution and re-applies the
primal bounds through `truncated` or `censored`. A distribution whose `params`
does not match its constructor, or that defines no `params`, raises an
`ArgumentError` naming the type.

There is no type bound on `d`, so a type that implements the univariate
interface without subtyping `UnivariateDistribution` rebuilds too.

# Arguments
- `d`: the univariate distribution to rebuild from primal parameters.

# Examples
```jldoctest
julia> using EpiAwareADTools: primal_distribution

julia> using Distributions

julia> primal_distribution(Gamma(2.0, 1.0)) == Gamma(2.0, 1.0)
true

julia> primal_distribution(truncated(Gamma(2.0, 1.0), 0.0, 10.0)) ==
       truncated(Gamma(2.0, 1.0), 0.0, 10.0)
true
```
"""
function primal_distribution(d)
    D = Base.typename(typeof(d)).wrapper
    applicable(params, d) || _no_params(d)
    p = map(primal, params(d))
    hasmethod(D, typeof(p)) || _unreconstructable(d, D)
    return D(p...)
end

# `params(::Truncated)` has no matching constructor; rebuild
# through the public `truncated` instead.
function primal_distribution(d::Truncated)
    return truncated(
        primal_distribution(d.untruncated);
        lower = primal(d.lower), upper = primal(d.upper)
    )
end

# `params(::Censored)` has the same shape and the same defect.
function primal_distribution(d::Distributions.Censored)
    return censored(
        primal_distribution(d.uncensored);
        lower = primal(d.lower), upper = primal(d.upper)
    )
end

# `params(::AffineDistribution)` contains the inner distribution `d.ρ`, which
# `primal` does not strip on its own.
function primal_distribution(d::Distributions.AffineDistribution)
    return Distributions.AffineDistribution(
        primal(d.μ), primal(d.σ), primal_distribution(d.ρ)
    )
end

# `params(::MixtureModel)` returns component parameter tuples alongside weight
# probabilities rather than `(components, prior)`.
function primal_distribution(d::MixtureModel)
    cs = components(d)
    # Preallocating at the promoted return type keeps the component vector
    # concretely typed, which `collect(map(...))` does not for a `Union` of
    # component types.
    T = Base.promote_op(primal_distribution, eltype(cs))
    out = Vector{T <: Distributions.Distribution ? T : eltype(cs)}(
        undef, length(cs)
    )
    for i in eachindex(cs)
        out[i] = primal_distribution(cs[i])
    end
    return MixtureModel(out, Categorical(primal(probs(d))))
end

# Out of line so the rebuild path stays a plain dispatch.
@noinline function _no_params(d)
    throw(
        ArgumentError(
            "primal_distribution cannot rebuild a $(typeof(d)): it has " *
                "no `Distributions.params` method. Define `params` for this " *
                "type, or a `primal_distribution` method for it."
        )
    )
end

@noinline function _unreconstructable(d, D)
    throw(
        ArgumentError(
            "primal_distribution cannot rebuild a $(typeof(d)): its " *
                "`params` do not match a `$(D)` constructor. Define a " *
                "`primal_distribution` method for this type."
        )
    )
end
