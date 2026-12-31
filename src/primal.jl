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

# The number a branch compares. A plain float is compared as it is, as Mooncake
# pays for each call of `primal`, which it must not trace.
_plain(x) = primal(x)
_plain(x::Base.IEEEFloat) = x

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

It is [`map_params`](@ref) with [`primal`](@ref), so a law of your own needs
only a `map_params` method. A distribution whose `params` does not match its
constructor raises an `ArgumentError` naming the type.
The hooks use it to read the ends of a law on a ReverseDiff tape, and raise
that error where an end it cannot rebuild is infinite and depends on the
parameters.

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
primal_distribution(d) = map_params(primal, d)
