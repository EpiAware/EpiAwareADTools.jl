# Public API — EpiAwareADTools.jl

    EpiAwareADTools

The EpiAware org's shared home for automatic-differentiation safety machinery
and AD workarounds. Every entry is a fix hosted here while the real fix is
pursued upstream, so each is documented with the upstream package or issue it
stands in for and deleted once that lands.

Five families make up the current surface. The tape-strip pair [`primal`](@ref)
and [`primal_distribution`](@ref) reduce an AD-wrapped scalar or distribution to
its underlying primal, keeping a non-differentiable hyperparameter (an
integration window, a clamp location) off the AD path. The AD-safe evaluation
hooks [`cdf_ad_safe`](@ref), [`logcdf_ad_safe`](@ref), [`ccdf_ad_safe`](@ref),
[`logccdf_ad_safe`](@ref), [`pdf_ad_safe`](@ref), [`logpdf_ad_safe`](@ref), and
[`quantile_ad_safe`](@ref)
are extension points a wrapper package overloads for its own component types;
their `Gamma` methods route through an analytic gamma-CDF derivative that stands
in for the differentiability `SpecialFunctions.gamma_inc` leaves unimplemented,
and their `Beta` methods do the same for `SpecialFunctions.beta_inc`'s missing
shape-parameter derivatives. Derived incomplete-Gamma and incomplete-Beta
families (`Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime`, `FDist`),
`TDist`, `Distributions.AffineDistribution`, and `UnivariateMixture` compose
over that same machinery, with [`quantile_ad_safe`](@ref) recovering exact
first- and second-order AD derivatives via two log/CDF Newton implicit-function
steps from a `nondifferentiable` primal quantile.
[`nondifferentiable`](@ref) generalises
`primal`'s own discipline to an arbitrary user-supplied function: a
deliberate, user-facing opt-out from differentiation, never a hidden default.
[`logsumexp_stream`](@ref) is the shared
streaming log-sum-exp accumulator for an infinite series over an unbounded
discrete support, stopping only after a run of consecutive terms has left
the total unchanged rather than at the first negligible term. The
reparameterisation-trick pair [`fixed_draw`](@ref) and [`ad_eltype`](@ref)
is the mirror image of the tape-strip pair: [`fixed_draw`](@ref) pins a
random draw as a constant realisation the parameters vary against, and
[`ad_eltype`](@ref) resolves the type a parameter-dependent accumulator
combined with such a draw should be seeded at, so its derivative is not
silently severed.

Per-backend behaviour (ForwardDiff, ReverseDiff, Enzyme, Mooncake,
ChainRulesCore) is supplied by package extensions loaded when each backend is
present.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(cdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
0.800852

julia> EpiAwareADTools.primal(3.0)
3.0
```

## `Constant`

An argument of [`forward_differentiated`](@ref) that carries no derivative,
such as a vector of days that are data. Mooncake cannot tell that for itself,
and differentiates `f` directly when a float array argument is not marked. The
derivative in a marked argument is zero.

# Fields
- `value`: the argument, as `f` receives it.

# Examples
```jldoctest
julia> using EpiAwareADTools: forward_differentiated, Constant

julia> using Distributions

julia> masses(d, days) = [cdf(d, t) - cdf(d, t - 1) for t in days];

julia> forward_differentiated(masses, LogNormal(1.0, 0.5), Constant([1.0])) ==
       masses(LogNormal(1.0, 0.5), [1.0])
true
```

## `ad_eltype`

Resolve the element type a parameter-dependent accumulator should be
seeded at, so a derivative threaded through it is not silently severed.

Accumulating a quantity that depends on differentiated parameters — for
example summing per-draw contributions against a set of
[`fixed_draw`](@ref) realisations — needs its running total, or any
buffer it is written into, to carry the parameters' own AD-wrapped type
from the FIRST term onward. Seeding it with a plain `Float64` `zero`, or
preallocating a buffer at `Float64`, works only until a differentiated
term is combined with it: ForwardDiff and ReverseDiff (tape mode) each
thread their own wrapper type (a `Dual`, a `TrackedReal`) through the live
computation, and writing that wrapper into a concretely-`Float64`-typed
slot raises a `MethodError` rather than quietly losing the derivative.

`ad_eltype(x)` returns the type to seed with: `typeof(x)` for a plain
`Real` (so `zero(ad_eltype(3.0)) === 0.0` when nothing is differentiated),
and the `promote_type` across a `Tuple`'s or `AbstractArray`'s elements
otherwise, so a caller mixing a differentiated parameter alongside a
`fixed_draw` constant in the same container still resolves to the wider,
differentiated type. Enzyme and Mooncake trace plain `Float64` code by
source transformation rather than threading a wrapper type through the
primal computation, so `ad_eltype` is a harmless no-op — always
`Float64` — on those two backends; it does the real work on ForwardDiff
and ReverseDiff, where the parameter genuinely carries a different
runtime type.

# Arguments
- `x`: the differentiated parameter(s): a `Real`, or a `Tuple`/
  `AbstractArray` of such (mixed types promoted to their common type).

# Examples
```jldoctest
julia> using EpiAwareADTools: ad_eltype, fixed_draw

julia> T = ad_eltype(3.0);

julia> total = zero(T);

julia> for zi in fixed_draw.([0.1, 0.4, 0.9])
           total += zi
       end

julia> round(total; digits = 1)
1.4
```

# See also
- [`fixed_draw`](@ref): the matching realisation-pinning half
- [`primal`](@ref): the tape-strip discipline `fixed_draw` reuses

## `ccdf_ad_safe`

AD-safe `ccdf(dist, u)`: the survival ``1 - F(u)``.

`ccdf_ad_safe` is the survival companion to [`cdf_ad_safe`](@ref). Generic
dispatch falls through to `Distributions.ccdf`; the `Gamma` method routes
through the AD-safe ``F`` so the survival differentiates w.r.t. the Gamma
shape/scale.

An extension point: a downstream package adds methods for its own component
types, the same pattern as [`pdf_ad_safe`](@ref).

# Arguments
- `dist`: the distribution whose survival is evaluated. The fallback carries
  no type bound, so a leaf implementing the `Distributions` generic without
  subtyping `UnivariateDistribution` is accepted.
- `u`: the evaluation point.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(ccdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
0.199148
```

## `cdf_ad_safe`

AD-safe `cdf(dist, u)` companion to [`logcdf_ad_safe`](@ref).

Same dispatch idea: route `Gamma` through [`_gamma_cdf`](@ref) so a CDF
evaluation remains differentiable under reverse-mode AD in its shape/scale. A
downstream numeric kernel that evaluates components through this hook can add a
method for a component type with a non-AD-safe `cdf`.

A `Poisson`, `NegativeBinomial` or `Binomial` CDF differentiates in its rate or
success probability. At a rate of `0`, or a probability of `0` or `1`, that
gradient is `0`, as for a `Gamma` or `Beta` at the edge of its support.

An extension point: a wrapper package adds methods the same way as
[`pdf_ad_safe`](@ref).

The hooks read the ends of a law's support.
Its `minimum` and `maximum` should each infer one concrete type, or Enzyme can
fail.
A wrapper that defines or forwards them can convert them with `float`.

# Arguments
- `dist`: the distribution whose CDF is evaluated. The fallback carries no
  type bound, so a leaf implementing the `Distributions` generic without
  subtyping `UnivariateDistribution` is accepted.
- `u`: the evaluation point.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(cdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
0.800852
```

## `dynamicppl_runtime_activity`

    dynamicppl_runtime_activity(mode)

The Enzyme `mode` with runtime activity set, for differentiating the
evaluation of a DynamicPPL model.

This is the one named exception to strict Enzyme. DynamicPPL's `_evaluate!!`
stores the model's constant arguments into the evaluation state, which holds
the differentiable log-density accumulators. Static activity analysis cannot
prove that constant store safe, so strict Enzyme raises an
`EnzymeRuntimeActivityError` in forward and reverse mode. Use this mode for
scenarios that differentiate a DynamicPPL model and nothing else, and keep
every other scenario on plain `Enzyme.Forward` and `Enzyme.Reverse`.

The Enzyme extension adds the method, so this package needs no dependency on
Enzyme. Load Enzyme to use the function.

The upstream report is drafted in the EpiAwareAgentReports repository, in
`ecosystem-triage-2026-12/upstream/dynamicppl-enzyme-runtime-activity.md`.
Delete this function once DynamicPPL differentiates under strict Enzyme.

# Examples
```julia
using ADTypes: AutoEnzyme
using Enzyme: Enzyme
using EpiAwareADTools: dynamicppl_runtime_activity

backend = AutoEnzyme(; mode = dynamicppl_runtime_activity(Enzyme.Reverse))
```

## `fixed_draw`

Pin a draw as a fixed, non-differentiated realisation for the
reparameterisation trick.

Differentiating a quantity built from a random draw only makes sense when
the draw is held fixed while the parameters vary against it — the
common-random-numbers discipline. `fixed_draw(x)` strips any AD wrapper
from `x` via [`primal`](@ref): the identical mechanism `primal` already
applies to a non-differentiable hyperparameter, given a distinct name here
because the value being frozen is a REALISED DRAW, not a structural
hyperparameter. It accepts exactly what `primal` does — a plain `Real`
(returned unchanged, keeping its own float type), or a `Tuple`/
`AbstractArray` of such, stripped elementwise and recursively — so a
single draw or a whole batch of them pins the same way.

CAUTION — `fixed_draw` only guards against an AD wrapper that survives the
sampling step itself (for example a distribution whose sampler reads its
`Dual`-valued bounds and returns a `Dual`). It does NOT by itself
implement the common-random-numbers discipline: the draw must already be
independent of the differentiated parameters — generated from their
`primal` values, or before the parameters vary at all — or the resulting
gradient is wrong rather than merely imprecise. See [`ad_eltype`](@ref)
for the matching half: the type a parameter-dependent accumulator
combined with a fixed draw should be seeded at.

# Arguments
- `x`: the draw, or a container of draws, to pin as a constant.

# Examples
```jldoctest
julia> using EpiAwareADTools: fixed_draw

julia> z = fixed_draw(rand(3));

julia> length(z)
3
```

# See also
- [`primal`](@ref): the mirror-image tape-strip this delegates to
- [`ad_eltype`](@ref): the matching accumulator element-type resolver

## `forward_differentiated`

`f(dist, args...)`, differentiated in forward mode inside a reverse pass.

On a reverse backend the call is one rule: its derivatives come from a
`ForwardDiff` pass and are pulled back from there. Enzyme and Mooncake have a
rule for a law held in plain bits, taken in its floating point fields, when
ForwardDiff is loaded. On ReverseDiff the law is rebuilt with
[`map_params`](@ref), which a law of your own needs a method for, and the call
is one node whose value and derivatives are worked out again on every replay of
a compiled tape, so choices `f` makes from values, such as an integration
range, are made again too. Plain and forward-mode calls are `f(dist, args...)`.

`f` returns a number or a vector of numbers. A function with captured values,
whether `f` or one held by `dist`, is not reached by the pass, so such a call
is differentiated as if `forward_differentiated` were not there. A compiled
ReverseDiff tape cannot replay it, and says so, if `dist` holds such a function
or `f` captured numbers on the tape.

# Arguments
- `f`: the function, which must accept `ForwardDiff.Dual` parameters.
- `dist`: the law.
- `args`: passed to `f`; numbers or arrays of numbers on the tape get
  derivatives too. Wrap data in [`Constant`](@ref).

# Examples
```jldoctest
julia> using EpiAwareADTools: forward_differentiated

julia> using Distributions

julia> masses(d, days) = [cdf(d, t) - cdf(d, t - 1) for t in days];

julia> forward_differentiated(masses, LogNormal(1.0, 0.5), 1:3) ==
       masses(LogNormal(1.0, 0.5), 1:3)
true
```

## `has_own_method`

    has_own_method(f, types)

Whether `f` has a method for the argument types `types` whose first argument
has a declared type.

# Arguments
- `f`: the function.
- `types`: the argument types, as a tuple type, as for `hasmethod`.

# Returns
It returns `false` when there is no
method, and when the method that applies takes an untyped first argument, such
as `Statistics.quantile(itr, p)` or `Statistics.mean(itr)`. It returns `true`
when the first argument has a declared type, even a wide one such as
`AbstractVector`.

The answer is decided in the world age of the calling task, because that is
the world in which the caller's own call resolves. A method defined after a
first call is seen on the next call from a later world, and not from an older
one. The answer is cached for each function type and argument types, and the
cache is cleared when the world age changes.

Pass a type that inference knows, such as `Tuple{typeof(x)}` built at the call
site, and not a `DataType` held in a variable. Then the call is specialised and
a call that hits the cache does not allocate.

# Examples
```jldoctest
julia> using EpiAwareADTools: has_own_method

julia> using Distributions: Normal, quantile

julia> has_own_method(quantile, Tuple{Normal{Float64}, Float64})
true

julia> struct Duck end

julia> has_own_method(quantile, Tuple{Duck, Float64})
false
```

## `logccdf_ad_safe`

AD-safe `logccdf(dist, u)`: the log survival ``\log(1 - F(u))``.

`logccdf_ad_safe` is the log-survival companion to [`logcdf_ad_safe`](@ref).
Generic dispatch falls through to `Distributions.logccdf`; the `Gamma` method
routes through [`_gamma_logccdf`](@ref), which computes the survival directly
rather than as ``1 - F``, so a survival term differentiates w.r.t. the Gamma
shape/scale (the stock `logccdf(::Gamma)` calls `_gammalogccdf`, which has no
`ForwardDiff.Dual` shape method and errors) *and* stays accurate far into the
right tail, where ``F`` itself has already rounded to `1`.

An extension point: a downstream package adds methods for its own component
types, the same pattern as [`pdf_ad_safe`](@ref).

# Arguments
- `dist`: the distribution whose log survival is evaluated. The fallback
  carries no type bound, so a leaf implementing the `Distributions` generic
  without subtyping `UnivariateDistribution` is accepted.
- `u`: the evaluation point.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(logccdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
-1.613706
```

## `logcdf_ad_safe`

AD-safe `logcdf(dist, u)` for use inside differentiable integrands.

`logcdf_ad_safe` is the log-CDF member of the AD-safe hook family. Generic
dispatch falls through to `Distributions.logcdf`. The `Gamma` method routes
through [`_gamma_cdf`](@ref) so its `ChainRulesCore.rrule` is picked up by
reverse-mode AD; without this, the integrand calls `gamma_inc` and breaks under
every supported AD backend.

An extension point: a downstream package adds methods for component types whose
stock `logcdf` is not AD-safe, the same pattern as [`pdf_ad_safe`](@ref).

# Arguments
- `dist`: the distribution whose log CDF is evaluated. The fallback carries
  no type bound, so a leaf implementing the `Distributions` generic without
  subtyping `UnivariateDistribution` is accepted.
- `u`: the evaluation point.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(logcdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
-0.222079
```

## `logpdf_ad_safe`

AD-safe `logpdf(dist, t)`, the log-density companion to [`pdf_ad_safe`](@ref).

Generic dispatch falls through to `Distributions.logpdf`. Methods exist where the
stock log-density breaks under the supported AD backends or leaks `NaN`
partials:
- `Beta` evaluates `(α - 1) log t + (β - 1) log1p(-t) - logbeta(α, β)` inside
  the support and returns `-Inf` outside it.
- The positive-support families (`Gamma`, `Erlang`, `InverseGamma`, `Chi`,
  `Chisq`, `BetaPrime`, `FDist`, `LogNormal`, `Weibull`) return a typed `-Inf`
  below zero rather than throwing or producing `NaN` partials.
- At the edge of the support these and `Beta` return the limit of the log
  density, which is `Inf` for a shape below one.
- `AffineDistribution` and `UnivariateMixture` compose over the inner hook, and
  `Skellam` returns `-Inf` off the integers.

[`quantile_ad_safe`](@ref) uses it for its deep-tail Newton steps. An extension
point: a wrapper package adds a method for its own component type, the same
pattern as [`pdf_ad_safe`](@ref).

# Arguments
- `dist`: the component distribution whose log-density is evaluated.
- `t`: the evaluation point.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(logpdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
-1.901388
```

## `logsumexp_stream`

A differentiable streaming log-sum-exp accumulator over an unbounded
discrete support.

`logsumexp_stream(log_term)` computes `log(Σ_{k≥0} exp(log_term(k)))`
without materialising the full term sequence: it adds each `log_term(k)` to the
running total in log space as it arrives, for `k = 0, 1, 2, …`. It stops
only once the running total has been unchanged within `atol` for
`min_stable_terms` CONSECUTIVE further terms — not at the first negligible
term, which would silently truncate a heavy tail that dips low for a term
or two and then recovers. A total that is still `-Inf` does not count as
stable, so a series may start with any number of empty terms. One that is
empty for all `max_terms` terms has the value `-Inf`.

A compiled ReverseDiff tape keeps the number of terms it recorded. Each replay
checks that the total still settles in them, and raises an error to say the
tape should be recorded again if it does not.

This is still a fixed-lookahead rule, not a proof of convergence: a
sequence with a genuine plateau of `min_stable_terms` or more consecutive
negligible terms, followed by a later resurgence, is indistinguishable
from true convergence and will stop early regardless of what comes after.
A caller expecting a distribution with a long flat middle should raise
`min_stable_terms` accordingly.

Returns a `NamedTuple` `(value, terms_used, converged)`: `value` is the
accumulated log-sum (differentiable in whatever `log_term` closes over),
`terms_used` is how many terms were consumed, and `converged` is `true`
unless `max_terms` was reached first. When `max_terms` is reached without
stabilising, the default (`strict = true`) raises a descriptive `error`
rather than silently returning a partial sum; pass `strict = false` to
receive the partial result with `converged = false` instead (the function
itself never logs — a `@warn`/`@info` anywhere in this body would break
Mooncake's whole-function transform even on an unreached branch, so a
caller that wants a warning checks `result.converged` after the call
returns and logs it there).

Every supported AD backend (ForwardDiff, ReverseDiff, Enzyme, Mooncake,
ChainRulesCore) differentiates straight through `value`: the accumulator is
plain generic Julia control flow over whatever real (or AD-wrapped) values
`log_term` returns, calling no non-differentiable primitive, so it needs no
bespoke per-backend rule — the same as a plain `sum(logpdf.(...))` loop.

# Arguments
- `log_term`: a function `k::Int -> Real` returning the log of the `k`-th
  term (`k = 0, 1, 2, …`), possibly carrying a live AD wrapper.

# Keyword Arguments
- `atol`: the per-term change below which a term counts as "stable"
  (default `1e-12`).
- `min_stable_terms`: how many CONSECUTIVE further terms must each leave
  the running total unchanged within `atol` before stopping (default `8`).
- `max_terms`: the hard cap on terms consumed (default `10_000`).
- `strict`: when `true` (default), raise an `error` if `max_terms` is
  reached without stabilising; when `false`, return the partial result
  with `converged = false` instead.

# Examples
```jldoctest
julia> using EpiAwareADTools

julia> result = logsumexp_stream(k -> -Float64(k));

julia> result.value ≈ log(1 / (1 - exp(-1)))
true

julia> result.converged
true
```

## `map_params`

Rebuild a law with `g` applied to each of its real parameters.

The parameters are visited in a fixed order, so a `g` that collects them and a
`g` that hands new values back line up. Integers, such as a `Binomial` trial
count, and absent bounds are left as they are. The law is rebuilt without
argument checks.

A `Truncated` or `Censored` maps its inner law, its bounds and the masses it
stores, each as its own parameter. Add a method for a law of your own whose
`params` do not match a constructor.

# Arguments
- `g`: applied to each real parameter; it returns the replacement value.
- `d`: the law to rebuild.

# Examples
```jldoctest
julia> using EpiAwareADTools: map_params

julia> using Distributions

julia> map_params(x -> 2x, Gamma(2.0, 1.0)) == Gamma(4.0, 2.0)
true

julia> map_params(x -> x + 1, truncated(Normal(0.0, 1.0); upper = 3.0)).upper
4.0
```

## `matrix_exp`

    matrix_exp(A)

The matrix exponential `exp(A)` of a square real matrix, by scaling and
squaring with a Taylor inner series.
Where the diagonal rates differ by more than a factor of 1e4, the first
squarings are of `exp - I`, so that the slow rates are not lost.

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

## `matrix_exp_frechet`

    matrix_exp_frechet(A, E)

The Fréchet derivative of [`matrix_exp`](@ref) at `A` in the direction `E`: the
upper-right block of `exp([A E; 0 A])`.

With `A'` and a cotangent `Ȳ` it is the adjoint, so one routine gives both the
forward and the reverse rule. The derivative is linear in `E`, so `E` is
divided by its largest entry before the exponential and multiplied back after.
That keeps a very large direction or cotangent from forcing extra squarings.
An infinite or `NaN` entry of `E` gives a result of `NaN`s, so that a gradient
there lets a sampler reject the step.

# Examples
```jldoctest
julia> using EpiAwareADTools

julia> EpiAwareADTools.matrix_exp_frechet([0.0 0.0; 0.0 0.0], [1.0 2.0; 3.0 4.0])
2×2 Matrix{Float64}:
 1.0  2.0
 3.0  4.0
```

## `matrix_exp_scaled`

    matrix_exp_scaled(A)

`exp(A)` as a pair `(E, logscale)` with `exp(A) = E * exp(logscale)`.

The squarings of [`matrix_exp`](@ref) run on `E` with each result divided by
its largest entry, and the logarithm of that entry is added to `logscale`.
A large time then does not underflow before the caller takes a logarithm.
When `A` has an infinity norm of at most one there is no squaring, `logscale`
is zero and `E` is `matrix_exp(A)`.
A compiled ReverseDiff tape works out the squarings again on every replay.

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

## `matrix_expm1`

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

## `nondifferentiable`

Hold a function out of differentiation: a deliberate, user-facing opt-out.

`nondifferentiable(f)` returns a callable that strips every argument to its
primal via [`primal`](@ref), calls `f` on the stripped arguments, and strips
the RESULT the same way — so the call contributes exactly zero derivative on
every supported backend (ForwardDiff, ReverseDiff, Enzyme, Mooncake,
ChainRulesCore-consuming backends), regardless of what `f` computes
internally. This generalises the discipline [`primal`](@ref) already applies
to itself (the per-backend `@non_differentiable`/`inactive`/`@zero_derivative`
rules) to an arbitrary function the caller names, written once here rather
than threaded by hand through downstream code.

Because differentiation stays the norm and this is an explicit opt-out, every
argument AND `f`'s result must be something [`primal`](@ref) can strip — a
`Real`, a `Tuple` or `AbstractArray` of such (nested to any depth), or a type a
`primal` method already covers. Anything else raises a `MethodError` naming the
missing `primal` method, a loud failure rather than a silently wrong
derivative; add a `primal` method for that type (the same pattern
[`primal_distribution`](@ref) follows for a distribution's parameters) to cover
it. A STRUCT's constructor is itself callable, so wrapping it the same way —
`nondifferentiable(QuadratureGrid)` — holds construction out of
differentiation too, once the struct's own type has a `primal` method (there
is deliberately no generic reflection-based `primal` fallback for an
arbitrary struct: `isstructtype` is `true` for `Dict`, `Module` and every
concrete function type — a closure, or `typeof(sin)` — as well as a user's
own type, so a blanket fallback over every struct type would silently
mishandle values this package was never asked to touch).

CAUTION — a captured value, not just an explicit argument, is also held
constant: if `f` is a closure over a live differentiated value (rather than
receiving it as an argument), that captured contribution is silently
dropped too, consistently across every backend (confirmed directly: a
closure capturing a component of the vector being differentiated reports
the SAME reduced gradient under ForwardDiff, ReverseDiff, Enzyme, and
Mooncake alike). This is the correct, deliberate consequence of "everything
in this call is a constant" — never close over a value you still want
differentiated.

A compiled ReverseDiff tape is replayed at new values. A float, an array of
floats, or those in a tuple, is then worked out again, still with no
derivative, whether the values `f` reads are arguments or captured. Anything
else, such as a count or a flag that picks a branch, is fixed in the tape. A
replay that gives a new one throws an `ArgumentError`, unless
`accept(recorded, new)` is `true`, when the recorded one is kept. For a count
that only sizes a buffer, `accept = >=` lets it get smaller.

# Arguments
- `f`: the function (or callable, including a struct's own constructor) to
  hold out of differentiation.

# Keyword Arguments
- `accept`: whether a replay may keep the recorded count or flag, given the
  new one.

# Examples
```jldoctest
julia> using EpiAwareADTools: nondifferentiable

julia> window_midpoint(lo, hi) = (lo + hi) / 2;

julia> frozen_midpoint = nondifferentiable(window_midpoint);

julia> frozen_midpoint(0.0, 1.0)
0.5

julia> lags = nondifferentiable(x -> ceil(Int, x); accept = >=);

julia> lags(2.4)
3
```

## `pdf_ad_safe`

AD-safe `pdf(dist, t)` for a component density inside a differentiable
quadrature.

`pdf_ad_safe` is the density companion to [`cdf_ad_safe`](@ref). Generic
dispatch falls through to `Distributions.pdf`, and a downstream extension adds a
method for a component whose stock `pdf` routes through functions that are not
differentiable under the supported AD backends.

An extension point: a wrapper package hooks it so its modified components stay
differentiable inside the quadrature, the same pattern as [`ccdf_ad_safe`](@ref).

# Arguments
- `dist`: the component distribution whose density is evaluated. The fallback
  carries no type bound, so a leaf implementing the `Distributions` generic
  without subtyping `UnivariateDistribution` is accepted.
- `t`: the evaluation point.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(pdf_ad_safe(Gamma(2.0, 1.0), 3.0); digits = 6)
0.149361
```

## `primal`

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

## `primal_distribution`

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

## `psd_sqrt`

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

## `quantile_ad_safe`

AD-safe `quantile(dist, p)` for differentiating quantiles with respect to both
distribution parameters and `p`.

Generic dispatch falls through to `Distributions.quantile`, which already
differentiates natively for closed-form families such as `Normal`, `LogNormal`,
`Exponential`, and `Weibull`. Incomplete-Gamma/Beta families (`Gamma`, `Beta`,
`Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime`, `FDist`, `TDist`) and
`UnivariateMixture` solve via a two-step Newton implicit-function envelope around
the primal quantile, using log-space CDF/survival steps in the deep tails so
values, first derivatives, and nested `ForwardDiff` Hessians agree without
differentiating through `Rmath` or root-finding brackets. `AffineDistribution`
forwards directly to its inner distribution. When the plain quantile rounds to
the edge of the support, or a Newton step would leave it, the plain quantile is
returned, so a value never becomes `NaN`.

This stands in for the missing parameter derivatives of the special-function
inverses `gamma_inc_inv` and `beta_inc_inv` in `SpecialFunctions.jl`. It is
deleted once those, or `Distributions.quantile` for these families, are
differentiable upstream on the supported backends.

# Arguments
- `dist`: the distribution whose quantile is evaluated.
- `p`: the probability in `[0, 1]`.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> round(quantile_ad_safe(Gamma(2.5, 1.5), 0.5); digits = 6)
3.263595
```

## `safe_partype`

    safe_partype(d)

The element type that the parameters of `d` carry, so a buffer or accumulator
built from `d` can hold a ForwardDiff dual or a ReverseDiff tracked value.

A `Distribution` gives `Distributions.partype(d)`, a `Real` its own type and
an array its element type.
`partype` is `Float64` for a law with no method of its own, such as
`SurvivalDistributions.GeneralizedGamma`, so where it is `Float64` the types of
the law's fields are promoted with it.
Any other value gives the promoted type of its fields that are one of those
three, or `Float64` when it has none.
A package that wraps distributions adds a method for its own type.

# Examples
```jldoctest
julia> using EpiAwareADTools: safe_partype

julia> using Distributions: Gamma

julia> safe_partype(Gamma(2.0f0, 1.0f0))
Float32

julia> safe_partype(2.5)
Float64
```

## `track_rrule`

    track_rrule(f, args...)

Record one call of `f` on a ReverseDiff tape, differentiated by
`ChainRulesCore.rrule(f, args...)`.

Both the value and the derivative are worked out again each time a compiled
tape is replayed.
`ReverseDiff.@grad_from_chainrules` keeps the derivative of the recording, so a
replayed tape returns the gradient at the first point.

Only what happens inside `f` is redone.
A branch that the calling code takes from a tracked value is fixed on the tape
when it is recorded, as for any compiled tape.

Use it in a method of `f` for tracked arguments.
The method exists once `ReverseDiff` is loaded.

# Arguments
- `f`: a function with an `rrule` for the values of `args`.
- `args`: the arguments of `f`, at least one of them tracked by ReverseDiff.

# Examples

```julia
using EpiAwareADTools: track_rrule
using ReverseDiff: TrackedReal

square(x::Real) = x^2
# `ChainRulesCore.rrule(::typeof(square), x)` is defined as usual.
square(x::TrackedReal) = track_rrule(square, x)
```

## `truncated_ad_safe`

AD-safe `truncated(dist, lower, upper)`.

The `Distributions` constructor stores the boundary CDFs of the truncation
eagerly, so a bound at the edge of the support evaluates the CDF there. Under an
AD backend that evaluation can return `NaN` partials, for example
`Exponential` at `lower = 0` or `LogNormal` at `upper = Inf`, and every later
density, CDF or quantile of the truncated distribution inherits them.

`truncated_ad_safe` stores every bound it is given, but a bound that is at or
beyond the support edge adds nothing to the mass, since the CDF there is exactly
`0` or `1` and carries no derivative. It forms the mass of the other bound
from [`logcdf_ad_safe`](@ref) and
[`logccdf_ad_safe`](@ref), so the tail regimes those hooks cover, including the
log-space `Gamma` and `Beta` rules, apply to the bounds. For a bound in the
right tail the mass is the difference of two survival probabilities, which keeps
its precision where the difference of two CDFs near `1` would not. The result is
a `Distributions.Truncated`, so its `logpdf`, `cdf` and `quantile` are the
stock methods.

The result type depends only on whether each bound is `nothing`, never on its
value, so the call infers: with no bounds the result is `dist` itself, and with
any bound it is a `Truncated`. On a compiled ReverseDiff tape with the point
as an input, take the log density from [`logpdf_ad_safe`](@ref): the stock
`logpdf` keeps the side of the window where the tape was recorded. A bound exactly at the support edge is
treated as adding no mass, so its derivative is `0`. That is the derivative
from outside
the support. For a density that is positive at the edge, such as a `Uniform`,
the derivative from inside is not `0`; differentiate in a bound strictly inside
the support if you need it.

# Arguments
- `dist`: the distribution to truncate.
- `lower`: the lower bound, or `nothing` for none.
- `upper`: the upper bound, or `nothing` for none.

# Keyword Arguments
- `lower`, `upper`: the same bounds, each `nothing` by default, for the form
  that takes `dist` alone.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> d = truncated_ad_safe(Exponential(2.0); lower = 0.0, upper = 5.0);

julia> d.lower, d.upper
(0.0, 5.0)

julia> truncated_ad_safe(Exponential(2.0); lower = 0.0).tp
1.0
```
