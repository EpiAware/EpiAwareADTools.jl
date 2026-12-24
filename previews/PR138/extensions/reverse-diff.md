# ReverseDiff extension

`EpiAwareADToolsReverseDiffExt` loads when `ReverseDiff` is loaded alongside `EpiAwareADTools`. ReverseDiff depends on `ChainRulesCore`, so loading it also loads the [ChainRulesCore extension](/extensions/chain-rules-core#ext-chain-rules-core), whose `rrule`s this extension lifts onto the tape.

## What it registers

A tape-strip method:

```julia
primal(x::TrackedReal) = primal(ReverseDiff.value(x))
```

Reading `.value` off a tape entry records no operation, so a value stripped this way stays a constant. That is the behaviour a non-differentiable hyperparameter wants. [`fixed_draw`](/lib/public#EpiAwareADTools.fixed_draw) delegates to [`primal`](/lib/public#EpiAwareADTools.primal) and so inherits it.

Tracked methods for the CDF primitives, `matrix_exp`, `matrix_expm1` and [`psd_sqrt`](/lib/public#EpiAwareADTools.psd_sqrt), each recorded through [`track_rrule`](/lib/public#EpiAwareADTools.track_rrule).

A compiled tape records one point and is replayed at others. `track_rrule` works out the value and the derivative again on each replay. `ReverseDiff.@grad_from_chainrules` keeps the derivative of the recording, so it is not used.

A replayed tape still keeps any branch Julia took outside these rules when it was recorded. A bare `logcdf` of a `Normal` or `LogNormal` picks a formula by value, so on a compiled tape send the call through [`forward_differentiated`](/lib/public#EpiAwareADTools.forward_differentiated). `truncated` picks the formula for its mass in the same way, so build a truncated law with [`truncated_ad_safe`](/lib/public#EpiAwareADTools.truncated_ad_safe); [`forward_differentiated`](/lib/public#EpiAwareADTools.forward_differentiated) raises an error when the replayed mass is wrong.

## What fails without it

The lifted rules are what put the analytic partials on the tape. Without them ReverseDiff either falls back to forward mode through `gamma_inc` or `beta_inc`, which have no `TrackedReal` method and so error, or, depending on the call site, traces the function body instead. Tracing is slower than calling the analytic `rrule` directly even in the cases where it does produce a number, and it still cannot supply the shape partial `SpecialFunctions` leaves `@not_implemented`.

Without the `primal(::TrackedReal)` method, `primal` is the identity on a tracked value. The value stays on the tape, and a quantity the caller intended as a constant keeps contributing a gradient.

## Upstream target

`SpecialFunctions.jl` carrying complete `ChainRule`s for `gamma_inc` and `beta_inc`, at which point the primitives and their lifts are all deleted. The `primal(::TrackedReal)` method goes with the rest of the tape-strip once a shared cross-backend stop-gradient primitive exists.
