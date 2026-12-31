# Methods added to Distributions

EpiAwareADTools owns no function or type in `Distributions.jl`, so every method on this page is type piracy by design. Each is deliberate, narrow and loaded only with the extension named below. Each is added only for argument types the stock method cannot differentiate, so the plain-float path stays on `Distributions`' own code. Each names the upstream fix that makes it redundant, and is deleted when that lands.

Aqua's piracy check runs on the package itself and does not cover extensions, so this page is the review list for them. A unit test (`test/unit/distributions_methods.jl`) pins the counts below, so a method added to an extension without a line here fails the test suite.

## Loaded with ForwardDiff

`EpiAwareADToolsForwardDiffExt` adds six methods to each of the nine families `Gamma`, `Beta`, `TDist`, `Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime` and `FDist`, 54 in all.

|                Function |                                          Signatures (`D` is the family) |                                                        Evaluates |
| -----------------------:| -----------------------------------------------------------------------:| ----------------------------------------------------------------:|
|  `Distributions.logcdf` | `(d::D{<:Dual}, x::Real)`, `(d::D, x::Dual)`, `(d::D{<:Dual}, x::Dual)` |   [`logcdf_ad_safe`](/lib/public#EpiAwareADTools.logcdf_ad_safe) |
| `Distributions.logccdf` | `(d::D{<:Dual}, x::Real)`, `(d::D, x::Dual)`, `(d::D{<:Dual}, x::Dual)` | [`logccdf_ad_safe`](/lib/public#EpiAwareADTools.logccdf_ad_safe) |

Why:
- `truncated(d, l, u)` normalises eagerly at construction through `logcdf` and `logccdf`.

- For these families the stock methods reach `StatsFuns` and `SpecialFunctions` functions (`gamma_inc`, `beta_inc`) that have no `Dual` method.

- So a truncated Gamma, Beta, Student-t or derived family cannot be built under ForwardDiff when a parameter or a bound carries a `Dual`.

- The `D{<:Dual}` method catches a `Dual` parameter with a constant bound, the `::Dual` method catches a `Dual` bound, and the both-`Dual` method resolves their overlap.

Why only `Dual` arguments: the methods are restricted to argument types `StatsFuns` cannot handle, so the float path, and every other backend, never sees them.

Not added: the location-scale wrapper `μ + σ * TDist(ν)` needs no methods of its own. `Distributions.logcdf(::ContinuousAffineDistribution, ::Real)` standardises the point and delegates to the inner distribution, so the methods above already catch it. Wrapper methods would only reintroduce an ambiguity with `Distributions`' own `logcdf(::TDist, ::Real)`.

Upstream fix: a differentiable `gamma_inc` and `beta_inc` in `SpecialFunctions.jl`, with `StatsFuns` using them. Deletion condition: `logcdf` and `logccdf` of these families differentiate under ForwardDiff without a method here.

## Loaded with SurvivalDistributions

`EpiAwareADToolsSurvivalDistributionsExt` adds one method.

|               Function |                                              Signature |                                                      Evaluates |
| ----------------------:| ------------------------------------------------------:| --------------------------------------------------------------:|
| `Distributions.logcdf` | `(d::SurvivalDistributions.GeneralizedGamma, t::Real)` | [`logcdf_ad_safe`](/lib/public#EpiAwareADTools.logcdf_ad_safe) |

Why:
- `SurvivalDistributions` defines `logccdf(::GeneralizedGamma, t)` but no `logcdf`.

- A direct `logcdf(GeneralizedGamma(θ...), t)` therefore falls to the generic `log(cdf(d, x))`, which reaches `StatsFuns._gammalogccdf` and throws on any `Dual`, `TrackedReal` or Mooncake type.

`cdf`, `ccdf` and `logccdf` are owned by `SurvivalDistributions`, and redefining them would be method overwriting, which breaks precompilation. They are left to the `cdf_ad_safe`, `ccdf_ad_safe` and `logccdf_ad_safe` hooks instead.

This method is additive only while upstream claims no `logcdf(::GeneralizedGamma, ::Real)` of its own. If upstream adds one, precompiling the extension fails with "Method overwriting is not permitted during Module precompilation" and names both definitions. That error is the signal to delete the method; no in-process test can catch it, because the failure lands while the extension precompiles.

Upstream fix: `SurvivalDistributions.jl` defines its own `logcdf` for `GeneralizedGamma`, or a differentiable Gamma CDF makes the generic fallback work. See [SurvivalDistributions hook methods](/tools/ad-safe-hooks#survival-hooks) for the hook methods the same extension adds.

## Related: rules on functions this package does not own

These are AD rules, not methods on a `Distributions` function, but they follow the same discipline.
- `EpiAwareADToolsEnzymeExt` adds an `EnzymeRules.@easy_rule` for `SpecialFunctions.gamma`, because Enzyme's own `EnzymeSpecialFunctionsExt` mis-lowers `gamma(x)` to the `loggamma` known-op and returns `ψ(x)`, which is wrong by a factor of `Γ(x)` in both modes. Deletion condition: Enzyme ships a correct `gamma` rule.

- The ChainRulesCore, Mooncake and ReverseDiff extensions define rules only for this package's own internal functions (`_gamma_cdf`, `_gamma_logccdf`, `_beta_cdf`, `_skellam_cdf` and friends), which is not piracy.
