@doc """
Strip any AD wrapper (ForwardDiff `Dual`, ReverseDiff `TrackedReal`,
Enzyme/Mooncake duals) from a scalar, returning its underlying primal value.

The generic method is the identity on a plain real, so a non-AD call keeps the
value's own float type (e.g. `Float32`). The per-backend extensions add the
unwrapping methods: `EpiAwareADToolsForwardDiffExt` and
`EpiAwareADToolsReverseDiffExt` supply value-reading methods, while
`EpiAwareADToolsChainRulesCoreExt` marks `primal` `@non_differentiable`,
`EpiAwareADToolsEnzymeExt` marks it `EnzymeRules.inactive`, and
`EpiAwareADToolsMooncakeExt` gives it a `@zero_derivative` rule. Together these
keep a non-differentiable hyperparameter — for example a quadrature window
endpoint, which is just *where* to integrate — off the AD path on every
backend.

Containers strip elementwise and recursively, so a nesting of them bottoms out
at a scalar method. `Tuple` covers the nested per-component parameter tuples a
composite distribution returns from `params`, which is what lets
[`primal_distribution`](@ref), and any caller mapping `primal` over `params(d)`,
handle a component whose parameter is itself a tuple. `AbstractArray` covers a
vector-valued hyperparameter such as a grid of integration nodes, and returns a
new container rather than stripping in place. `Nothing` passes through
unchanged, so a wrapper distribution's absent bound — the `nothing` a
one-sided `truncated`/`censored` stores — strips alongside its numeric
siblings.

This is the sanctioned replacement for the underscore-prefixed `_primal` that
ConvolvedDistributions.jl and CensoredDistributions.jl each carry internally;
it stays hosted here until those packages depend on it directly.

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

`params(d)` round-trips through the constructor for the Distributions.jl
families used here, so mapping [`primal`](@ref) over the parameters and calling
the wrapper constructor reconstructs the distribution with plain (AD-stripped)
parameters. The `check_args = false` keyword is intentionally not passed: the
original distribution already validated its parameters and the primal copy uses
the identical values. Reconstructing from primal parameters is what lets a
downstream package evaluate a non-differentiable quantity (such as a
quadrature-window quantile) on an integration component without live `Dual` or
`TrackedReal` parameters flowing into it.

A wrapper distribution whose `params` flattens its inner distribution's
parameters and appends its own — `Truncated` and `Censored` — cannot
round-trip through the positional constructor, so each has its own method
rebuilding the inner distribution recursively and re-applying the primal
bounds through the public `truncated`/`censored`. Any other distribution
whose `params` does not match its constructor raises an `ArgumentError`
naming the type rather than a `MethodError` naming a constructor the caller
never wrote.

There is no type bound on `d`, so a leaf implementing the univariate interface
without subtyping `UnivariateDistribution` rebuilds too, provided its `params`
round-trips through its own constructor. One that defines no
`Distributions.params` at all raises the same kind of `ArgumentError`.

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
