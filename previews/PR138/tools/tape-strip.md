# Tape-strip: `primal`

## The problem

A numeric routine sometimes needs a value that is a function of the model parameters but must not carry a gradient. The usual example is a quadrature window. The endpoint at which an infinite integration limit is clamped is a function of the component parameters. It is a hyperparameter of the quadrature, which says _where_ to integrate, and it should not be differentiated. If live `Dual` or `TrackedReal` parameters flow into the code that picks the endpoint, the AD backend traces functions it cannot handle. An example is `gamma_inc_inv` for a `Gamma` component under Enzyme. The differentiation then fails or returns `NaN`.

## The fix

[`primal`](/lib/public#EpiAwareADTools.primal) reduces an AD-wrapped scalar to its underlying value. [`primal_distribution`](/lib/public#EpiAwareADTools.primal_distribution) rebuilds a distribution from primal parameters. A quantity computed from primal parameters is a constant as far as AD is concerned, so it stays off the tape. `primal_distribution` has dedicated `Truncated`, `Censored`, `Distributions.AffineDistribution`, and `MixtureModel` methods. Their `params` does not round-trip through the positional constructor. For anything else that does not round-trip it raises an `ArgumentError` naming the type. The rebuild path carries no type bound, so a leaf that implements the univariate interface without subtyping `UnivariateDistribution` rebuilds too, provided its `params` round-trips.

```julia
using EpiAwareADTools, Distributions
using EpiAwareADTools: primal, primal_distribution

primal(3.0), primal_distribution(Gamma(2.0, 1.5))
```

```ansi
(3.0, Gamma(2.0, 1.5))
```

## What `primal` accepts

A `Real` is stripped to its underlying value. A `Tuple` or `AbstractArray` is stripped elementwise into a new container of the same shape. It recurses, so a nesting of either bottoms out at a scalar. `nothing` passes through unchanged, so the absent bound of a one-sided `truncated` or `censored` distribution strips alongside its numeric siblings. That covers a distribution's nested parameter tuples and a vector-valued hyperparameter such as a grid of integration nodes. Anything else raises a `MethodError` naming `primal`. Extend it with a method for your own type rather than relying on a fallback.

## Per-backend behaviour

The generic `primal` is the identity on a plain real, so a non-AD call keeps the value's own type. The extensions make it a genuine stop-gradient on each backend:
- `EpiAwareADToolsForwardDiffExt` and `EpiAwareADToolsReverseDiffExt` add methods that read the underlying value out of a `Dual` or `TrackedReal`.

- `EpiAwareADToolsChainRulesCoreExt` marks `primal` `@non_differentiable`.

- `EpiAwareADToolsEnzymeExt` marks it `EnzymeRules.inactive`.

- `EpiAwareADToolsMooncakeExt` gives it a `@zero_derivative` rule.

## Upstream target

There is no single upstream owner for a cross-backend stop-gradient. This pair is deleted once a shared primitive exists that marks a value non-differentiable uniformly across ForwardDiff, ReverseDiff, Enzyme, and Mooncake. Until then hosting one sanctioned `primal` here is better than each consumer package carrying its own underscore-prefixed copy.
