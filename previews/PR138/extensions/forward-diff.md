# ForwardDiff extension

`EpiAwareADToolsForwardDiffExt` loads when `ForwardDiff` is loaded alongside `EpiAwareADTools`. ForwardDiff dispatches on the `Dual` argument type and does not read ChainRules, so this extension adds methods directly rather than lifting the rules the [ChainRulesCore extension](/extensions/chain-rules-core#ext-chain-rules-core) defines.

## What it registers

A tape-strip method:

```julia
primal(x::Dual) = primal(value(x))
```

It recurses, so a nested `Dual` from a higher-order tag chain still reduces to the scalar value. [`fixed_draw`](/lib/public#EpiAwareADTools.fixed_draw) delegates to [`primal`](/lib/public#EpiAwareADTools.primal), so it becomes a genuine stop-gradient on this backend through the same method.

Seven methods each for `_gamma_cdf`, `_gamma_logccdf` and `_beta_cdf`, covering every combination of the three arguments in which at least one is a `Dual`. All of them route to a shared `_dual_eval` helper. The helper selects the outermost tag and partial width via `promote_type` and peels only the `Dual` arguments carrying that outer tag. It then calls the matching `_value_and_partials` helper and rebuilds a `Dual` from the analytic partials and the incoming ones. `Dual <: Real`, so the seven methods overlap. The three double-`Dual` methods and the all-`Dual` method resolve those overlaps. The `Dual` slots are deliberately left unparametrised. A shared `{T, V, N}` parametrisation across slots would pin the tags equal, the resolvers would then not dominate the mixed-tag intersections, and `detect_ambiguities` would flag every partial pair.

Peeling only the outermost tag preserves inner `Dual` layers and distinct lower-precedence tags, so nested `Dual`s (such as `ForwardDiff.hessian`) and mixed tags across arguments (such as nested `ForwardDiff.derivative`) differentiate cleanly.

Six `Distributions` methods each are defined for `Gamma`, `Beta`, `TDist`, `Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime`, and `FDist`. They are `logcdf` and `logccdf` over parameter `Dual`, point `Dual`, and both-`Dual`:

```julia
Distributions.logcdf(d::Gamma{<:Dual}, x::Real) = logcdf_ad_safe(d, x)
Distributions.logcdf(d::Gamma, x::Dual) = logcdf_ad_safe(d, x)
Distributions.logcdf(d::Gamma{<:Dual}, x::Dual) = logcdf_ad_safe(d, x)
```

and the `logccdf` counterparts for each family (`truncated` normalises eagerly at construction via `logcdf`/`logccdf`). Methods are added only for the `Dual` arguments `StatsFuns` cannot handle, so the plain float path is untouched. The `Gamma{<:Dual}` method catches `Dual` parameters with a constant evaluation point, the `::Dual` evaluation-point method catches a `Dual` bound, and the both-`Dual` method resolves their overlap.

```julia
using EpiAwareADTools, Distributions, ForwardDiff

ForwardDiff.derivative(k -> logcdf(Gamma(k, 1.5), 3.0), 2.0)
```

```ansi
-0.49496226621526745
```

## What fails without it

`StatsFuns._gammalogcdf` has no `Dual` method, and neither does the `beta_inc` path behind `logcdf(::Beta)`. A `truncated(Gamma; lower)` builds its normaliser eagerly at construction, so constructing one with `Dual` parameters breaks under ForwardDiff before any density is evaluated. The `logcdf`/`logccdf` methods above are what close that gap, by routing through [`logcdf_ad_safe`](/lib/public#EpiAwareADTools.logcdf_ad_safe) and [`logccdf_ad_safe`](/lib/public#EpiAwareADTools.logccdf_ad_safe) and so through the analytic shape and scale partials.

Without the `Dual` methods on the CDF primitives, the [AD-safe hooks](/tools/ad-safe-hooks#ad-safe-hooks) themselves have nothing differentiable to call, since the generic primitives return a plain float and drop the partials.

Without the `primal(::Dual)` method, `primal` is the identity on a `Dual`, so a strip a caller relied on silently does nothing and the gradient flows on through.

## Upstream target

The same condition as the rest of the family: a `Gamma` and `Beta` CDF differentiable in their parameters upstream. The `primal(::Dual)` method goes with the rest of the tape-strip once a shared cross-backend stop-gradient primitive exists.

The `Distributions.logcdf` and `Distributions.logccdf` methods this extension adds are listed, with their upstream fix and deletion condition, on [Methods added to Distributions](/tools/distributions-methods#distributions-methods).
