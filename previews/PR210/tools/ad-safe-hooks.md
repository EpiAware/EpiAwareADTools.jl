# AD-safe evaluation hooks

## The problem

The stock `Distributions.jl` evaluators for a `Gamma` or a `Beta` are not differentiable in the distribution's shape (and, for `Gamma`, scale). `cdf(::Gamma)` routes through `SpecialFunctions.gamma_inc` and `cdf(::Beta)` through `SpecialFunctions.beta_inc`. Both leave their shape partials unimplemented in their `ChainRule`s. The corresponding `logcdf` and `logccdf` paths have no `Dual` shape method either. These are `StatsFuns._gammalogcdf` and `_gammalogccdf`, and the `beta_inc`-routed `Beta` equivalents. A downstream numeric kernel that evaluates a Gamma or Beta component's CDF, survival, or density inside a differentiated integrand therefore breaks under every supported AD backend.

## The fix

Seven hooks give a wrapper package one sanctioned surface to evaluate a component through:
- [`cdf_ad_safe`](/lib/public#EpiAwareADTools.cdf_ad_safe)

- [`logcdf_ad_safe`](/lib/public#EpiAwareADTools.logcdf_ad_safe)

- [`ccdf_ad_safe`](/lib/public#EpiAwareADTools.ccdf_ad_safe)

- [`logccdf_ad_safe`](/lib/public#EpiAwareADTools.logccdf_ad_safe)

- [`pdf_ad_safe`](/lib/public#EpiAwareADTools.pdf_ad_safe)

- [`logpdf_ad_safe`](/lib/public#EpiAwareADTools.logpdf_ad_safe)

- [`quantile_ad_safe`](/lib/public#EpiAwareADTools.quantile_ad_safe)

Each is an extension point. The generic method falls through to the stock `Distributions` function, so a distribution that already differentiates cleanly is untouched. It carries no type bound on the distribution argument, so a leaf that implements the univariate interface through the `Distributions.jl` generic functions, without subtyping `UnivariateDistribution`, is evaluated the same way. The `Gamma` methods route through the [gamma-CDF derivative](/tools/gamma-cdf#gamma-cdf), and the `Beta` methods through the [beta-CDF derivative](/tools/beta-cdf#beta-cdf), so each stays differentiable in its parameters.

```julia
using EpiAwareADTools, Distributions

d = Gamma(2.0, 1.0)
cdf_ad_safe(d, 3.0), logccdf_ad_safe(d, 3.0)

db = Beta(2.0, 1.0)
cdf_ad_safe(db, 0.3), logccdf_ad_safe(db, 0.3)
```

```ansi
(0.08999999999999998, -0.0943106794712413)
```

## Student-t

A Student-t CDF is the regularised incomplete beta at `ν / (ν + x^2)`. So `logcdf(::TDist)` reaches `beta_inc` through `StatsFuns.tdistlogcdf` and inherits the `Beta` problem above. It bites earlier than the `Gamma` and `Beta` cases, because `truncated` normalises eagerly. `truncated(TDist(ν), l, u)` calls `logcdf` at construction, before any density is evaluated. A truncated t could not be built at all under AD. `tdistlogcdf` is typed `(ν::T, x::T)`, so it promotes an untouched degrees of freedom to the AD type. The break lands even when only a location and scale are being differentiated.

The `TDist` methods route through the internal `_t_cdf` family, which composes over the [beta-CDF derivative](/tools/beta-cdf#beta-cdf) rather than carrying rules of its own, and there are matching methods for the location-scale wrapper `μ + σ * TDist(ν)`.

```julia
dt = 0.3 + 1.4 * TDist(5.0)
cdf_ad_safe(dt, 1.0), logccdf_ad_safe(dt, 1.0)
```

```ansi
(0.6808505641795356, -1.1420958350382855)
```

Loading `ForwardDiff` additionally claims `Distributions.logcdf`/`logccdf` on `Dual` arguments for `TDist`, the same way the extension already does for `Gamma` and `Beta`, so `truncated` builds and a gradient flows straight through the stock call. The wrapper needs no methods of its own there. The stock affine `logcdf` standardises the evaluation point and delegates to the inner t. So a `Dual` location or scale arrives as a `Dual` point, and a `Dual` degrees of freedom as a `TDist{<:Dual}`. The other backends never surface a wrapper type to the primal computation, so they reach the same machinery through the hooks instead.

>
> `logcdf_ad_safe` and `logccdf_ad_safe` on a Student-t always evaluate the smaller of the two tails and never reconstruct it as `1 - F`. At `ν = 5` and `x = -1e8` the value agrees with the incomplete beta's own small-argument asymptote to nine significant figures, where the stock evaluator has already lost all but the first.
>

## Derived families, affine transforms, and mixtures

`Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime`, and `FDist` all route their CDF, survival, and density evaluations through `Gamma` or `Beta` internally. Their hooks therefore transform to the underlying `Gamma` or `Beta` distribution cleanly. `Distributions.ContinuousAffineDistribution` and `Distributions.DiscreteAffineDistribution` (`μ + σ * d`, for both positive and negative `σ`) delegate to the inner component's hooks. `UnivariateMixture` evaluates finite mixture sums in linear or log space using the non-differentiable component-sum primitives.

## AD-safe quantiles

`Distributions.quantile` for `Gamma`, `Beta`, `TDist`, their derived families, and `UnivariateMixture` solves a nonlinear root-finding problem. It works over non-differentiable special-function inverses (`gamma_inc_inv`, `beta_inc_inv`, or `Roots.find_zero`). That breaks AD backends or produces zero parameter partials. [`quantile_ad_safe`](/lib/public#EpiAwareADTools.quantile_ad_safe) computes the initial primal quantile under [`nondifferentiable`](/tools/nondifferentiable#nondifferentiable). It then runs two Newton implicit-function iterations using the AD-safe CDF, log-CDF, log-CCDF, and density hooks. In the bulk the step is `x <- x - (F(x) - p) / f(x)`. In the tails it is the log-space `(log F - log p) / exp(log f - log F)` and `(log S - log(1 - p)) / (-exp(log f - log S))`. Because the primal root solves `F(x) = p`, each Newton step starts with zero primal residual and recovers exact first- and second-order derivatives (`ForwardDiff.hessian`) across every supported backend.

```julia
julia> using EpiAwareADTools, Distributions

julia> round(quantile_ad_safe(Gamma(2.0, 1.5), 0.75); digits = 6)
4.038952
```

## AD-safe truncation

`truncated(d, lower, upper)` evaluates the CDF of `d` at both bounds when it builds the truncation, and stores the results. At a bound on the edge of the support that evaluation can return `NaN` partials under an AD backend, and every later density, CDF or quantile of the truncated distribution inherits them.

```julia
julia> using EpiAwareADTools, Distributions, ForwardDiff

julia> f(θ) = logpdf(truncated_ad_safe(Exponential(θ[1]); lower = 0.0), 1.0);

julia> round.(ForwardDiff.gradient(f, [2.0]); digits = 6)
1-element Vector{Float64}:
 -0.25
```

[`truncated_ad_safe`](/lib/public#EpiAwareADTools.truncated_ad_safe) stores every bound but adds no mass for one at or beyond the support edge, where the CDF is exactly `0` or `1`. It forms the mass of the remaining truncation from [`logcdf_ad_safe`](/lib/public#EpiAwareADTools.logcdf_ad_safe) and [`logccdf_ad_safe`](/lib/public#EpiAwareADTools.logccdf_ad_safe), so the log-space `Gamma` and `Beta` tail rules apply to a bound deep in a tail. Two bounds in the right tail take the mass as a difference of survival probabilities, which keeps its precision. Here the lower bound `0` is the edge of the `Exponential` support, so the result is the `Exponential` itself and the gradient is that of its log-density, `-1/θ + x/θ²`. The stock `truncated(Exponential(θ); lower = 0.0)` returns `NaN` for the same gradient under ForwardDiff.

The result type depends only on whether each bound is `nothing`, so the call infers: no bounds give the distribution itself, and any bound gives a `Truncated`, so its `logpdf`, `cdf` and `quantile` are the stock methods. A bound exactly at the edge is treated as absent, so its derivative is `0`; differentiate in a bound strictly inside the support if you need its derivative.

## Extending the hooks

A wrapper package adds a method for its own component type. For example, a package whose modified density is not AD-safe under a given backend adds a `pdf_ad_safe` method for its type, and the numeric kernel that calls `pdf_ad_safe` then differentiates cleanly:

```julia
import EpiAwareADTools: pdf_ad_safe

pdf_ad_safe(d::MyModifiedDist, t::Real) = my_ad_safe_density(d, t)
```

## Survival distributions

Loading `SurvivalDistributions.jl` alongside this package adds hook methods for `SurvivalDistributions.GeneralizedGamma`, supplied by the `EpiAwareADToolsSurvivalDistributionsExt` extension.

A `GeneralizedGamma(σ, ν, γ)` carries an inner `Gamma(ν/γ, σ^γ)` and defines its survival as `logccdf(d, t) = logccdf(d.G, t^γ)`, so its CDF family inherits exactly the `Gamma` problem above: any kernel differentiating through a GeneralizedGamma leaf reaches `StatsFuns._gammalogccdf` and errors on every backend. The extension routes the inner Gamma through [`cdf_ad_safe`](/lib/public#EpiAwareADTools.cdf_ad_safe) at the transformed point `t^γ`. The transform and the inner shape/scale are elementary, so the gradient flows through all three parameters.

```julia
using SurvivalDistributions

dg = GeneralizedGamma(1.5, 2.0, 1.3)
cdf_ad_safe(dg, 3.0), logccdf_ad_safe(dg, 3.0)
```

```ansi
(0.8143002202039338, -1.6836239964288853)
```

The extension also claims `Distributions.logcdf(::GeneralizedGamma, ::Real)`. `SurvivalDistributions` defines `logccdf` but no `logcdf`. A bare `logcdf` call therefore falls through to the generic `logcdf(d, x) = log(cdf(d, x))`. From there it reaches the `SurvivalDistributions` method `cdf(GG, t) = 1 - exp(logccdf(d.G, t^γ))`. That lands back on the non-differentiable `_gammalogccdf`. `cdf`, `ccdf`, and `logccdf` are owned by `SurvivalDistributions` and are left alone. Redefining them would be method-overwriting piracy.

`SurvivalDistributions.LogLogistic` needs no methods: its evaluators are built from elementary operations and differentiate through the generic fallback.

## Skellam

`Distributions.cdf(::Skellam, ::Integer)` delegates to `StatsFuns.nchisqcdf` and from there to the `Rmath` C foreign call `:pnchisq`, which has no derivative across the supported AD backends. The `Skellam` hook methods route through the internal `_skellam_cdf` primitive and use the Poisson telescoping identities (`-pdf(d, k)` and `pdf(d, k + 1)`) for parameter derivatives. The complementary methods evaluate `_skellam_cdf(d.μ2, d.μ1, -k - 1)` directly so right-tail `ccdf_ad_safe` and `logccdf_ad_safe` avoid cancellation near one.

```julia
julia> using EpiAwareADTools, Distributions

julia> ds = Skellam(2.3, 1.7);

julia> round(cdf_ad_safe(ds, 1); digits = 6), round(ccdf_ad_safe(ds, 1); digits = 6)
(0.684682, 0.315318)
```

>
> `logccdf_ad_safe` on a `Gamma` (and so, transitively, on a `GeneralizedGamma`) routes through `_gamma_logccdf` (see the [Gamma-CDF derivative](/tools/gamma-cdf#gamma-cdf) page), which reads the survival directly from `SpecialFunctions.gamma_inc` rather than reconstructing it as `1 - F`. Its _value_ therefore tracks the stock `logccdf` at implementation tolerance across the whole domain, including deep into the right tail where `F` itself has already rounded to `1`. The _gradient_ stays finite and accurate to arbitrary tail depth as well. The `x` and `θ` partials reduce to the hazard-type ratio `f/Q` and are formed in log space as `exp(logpdf - logccdf)`, which never underflows. The shape partial divides the exact series by `gamma_inc`'s accurately-computed survival until a corrected asymptotic series is the more accurate. That is always so below `√eps` of the working float type, and at a much larger survival for a large shape. The relative error is about `1e-6` or better at every depth in Float64, and about `1e-11` or better at large shape.
>

## Deep tails

`logcdf_ad_safe` on a `Gamma` and a `Beta`, and `logccdf_ad_safe` on a `Beta`, are evaluated in log space. Forming `log(F)` from the probability returns `-Inf` once `F` falls below the smallest float, although `log F` is a finite number of order `a log z`. Every gradient is then `NaN`. Past that point the value comes from a convergent positive series, and the partials are analytic. Where the stock evaluator is accurate (the probability above `sqrt(floatmin)`) the two agree exactly, and the value is always the primal that the non-AD path returns. The `Beta` log-survival past the mean is read from the reflected log-CDF `log I_{1-x}(β, α)`, with the partials swapped.

Each backend reaches these functions through a single primitive per quantity (`_gamma_logcdf`, `_beta_logcdf`, `_beta_logccdf`) with one-pass value-and-partials evaluation, so the log-survival costs about the same as the log-CDF on every backend. Other families need no rule: the `Weibull` and `LogNormal` log-survival are finite and differentiable on all seven backends at the depths tested.

## Upstream target

The family exists because the Gamma and Beta CDFs are not differentiable in their parameters upstream — the same gaps the [gamma-CDF derivative](/tools/gamma-cdf#gamma-cdf) and the [beta-CDF derivative](/tools/beta-cdf#beta-cdf) (no tracking issue yet) fill. The hooks are deleted once a Gamma CDF and a Beta CDF differentiable in their parameters ship upstream and wrapper packages can call `cdf`/`logcdf` directly.
