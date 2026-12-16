# Internal Documentation

Documentation for `EpiAwareADTools`'s internal interface.

## Contents
- [Internal Documentation](internals#Internal-Documentation)
    - [Contents](internals#contents)
    - [Index](internals#index)
    - [Internal API](internals#Internal-API)

## Index
- [`EpiAwareADTools._NonDifferentiable`](#EpiAwareADTools._NonDifferentiable)
- [`EpiAwareADTools._beta_cdf`](#EpiAwareADTools._beta_cdf)
- [`EpiAwareADTools._beta_cdf_value_and_partials`](#EpiAwareADTools._beta_cdf_value_and_partials)
- [`EpiAwareADTools._beta_logccdf`](#EpiAwareADTools._beta_logccdf)
- [`EpiAwareADTools._beta_logccdf_value_and_partials`](#EpiAwareADTools._beta_logccdf_value_and_partials)
- [`EpiAwareADTools._beta_logcdf`](#EpiAwareADTools._beta_logcdf)
- [`EpiAwareADTools._beta_logcdf_value_and_partials`](#EpiAwareADTools._beta_logcdf_value_and_partials)
- [`EpiAwareADTools._beta_p_series`](#EpiAwareADTools._beta_p_series)
- [`EpiAwareADTools._dlogQ_da_maxiter`](#EpiAwareADTools._dlogQ_da_maxiter)
- [`EpiAwareADTools._dlogQ_da_tail_series`](#EpiAwareADTools._dlogQ_da_tail_series)
- [`EpiAwareADTools._gamma_cdf`](#EpiAwareADTools._gamma_cdf)
- [`EpiAwareADTools._gamma_cdf_value_and_partials`](#EpiAwareADTools._gamma_cdf_value_and_partials)
- [`EpiAwareADTools._gamma_logQ`](#EpiAwareADTools._gamma_logQ)
- [`EpiAwareADTools._gamma_logccdf`](#EpiAwareADTools._gamma_logccdf)
- [`EpiAwareADTools._gamma_logccdf_value_and_partials`](#EpiAwareADTools._gamma_logccdf_value_and_partials)
- [`EpiAwareADTools._gamma_logcdf`](#EpiAwareADTools._gamma_logcdf)
- [`EpiAwareADTools._gamma_logcdf_value_and_partials`](#EpiAwareADTools._gamma_logcdf_value_and_partials)
- [`EpiAwareADTools._gamma_p_series`](#EpiAwareADTools._gamma_p_series)
- [`EpiAwareADTools._grad_p_a_maxiter`](#EpiAwareADTools._grad_p_a_maxiter)
- [`EpiAwareADTools._grad_p_a_series`](#EpiAwareADTools._grad_p_a_series)
- [`EpiAwareADTools._rib_f`](#EpiAwareADTools._rib_f)
- [`EpiAwareADTools._skellam_cdf`](#EpiAwareADTools._skellam_cdf)
- [`EpiAwareADTools._skellam_cdf_value_and_partials`](#EpiAwareADTools._skellam_cdf_value_and_partials)
- [`EpiAwareADTools._t_ccdf`](#EpiAwareADTools._t_ccdf)
- [`EpiAwareADTools._t_cdf`](#EpiAwareADTools._t_cdf)
- [`EpiAwareADTools._t_logccdf`](#EpiAwareADTools._t_logccdf)
- [`EpiAwareADTools._t_logcdf`](#EpiAwareADTools._t_logcdf)
- [`EpiAwareADTools._t_pdf_at_zero`](#EpiAwareADTools._t_pdf_at_zero)
- [`EpiAwareADTools._t_tail`](#EpiAwareADTools._t_tail)
- [`EpiAwareADTools._use_dlogQ_tail`](#EpiAwareADTools._use_dlogQ_tail)
- [`EpiAwareADTools.matrix_exp_frechet`](#EpiAwareADTools.matrix_exp_frechet)
- [`EpiAwareADTools.matrix_expm1`](#EpiAwareADTools.matrix_expm1)

## Internal API

EpiAwareADTools._NonDifferentiable

```julia
struct _NonDifferentiable{F}
```

A callable wrapper holding a function out of differentiation.

`_NonDifferentiable(f)` (built via [`nondifferentiable`](/lib/public#EpiAwareADTools.nondifferentiable); use that, not this type, as the public entry point) strips every argument to its primal via [`primal`](/lib/public#EpiAwareADTools.primal) before calling `f`, and also strips `f`'s RESULT the same way, so the call contributes no derivative on any supported backend regardless of what `f` itself does internally — see [`nondifferentiable`](/lib/public#EpiAwareADTools.nondifferentiable) for the full contract.

---

**Fields**
- `f::Any`

EpiAwareADTools._beta_cdf

```julia
_beta_cdf(α::Real, β::Real, x::Real) -> Any

```

AD-safe regularised incomplete beta `I_x(α, β)` — the Beta(α, β) CDF at `x`.

Primal goes through `SpecialFunctions.beta_inc` (same path the non-AD hot path uses). AD coverage is supplied by per-backend extensions:
- `EpiAwareADToolsChainRulesCoreExt` defines the reverse-mode `rrule` and forward-mode `frule` (analytical partials, primal via `beta_inc`).

- `EpiAwareADToolsMooncakeExt` lifts both the rrule and frule into Mooncake (reverse and forward mode).

- `EpiAwareADToolsReverseDiffExt` lifts the rrule into ReverseDiff.

- `EpiAwareADToolsForwardDiffExt` defines `Dual` methods on `_beta_cdf` directly (forward-mode dispatches on argument types, not via ChainRules).

- `EpiAwareADToolsEnzymeExt` supplies the direct Enzyme rule.

The `α`/`β`-partials that `beta_inc`'s `ChainRule` leaves unimplemented are supplied by `_rib_value_and_partials`, following the continued fraction Boik & Robinson-Cox (1998) derive for the regularised incomplete beta's shape-parameter derivatives. This mirrors [`_gamma_cdf`](/lib/internals#EpiAwareADTools._gamma_cdf)'s role for `gamma_inc`. This machinery is deleted once `SpecialFunctions.jl` ships a differentiable `beta_inc`.

EpiAwareADTools._beta_cdf_value_and_partials

```julia
_beta_cdf_value_and_partials(
    α::Real,
    β::Real,
    x::Real
) -> NTuple{4, Any}

```

Primal value and analytical partials `(Ω, dα, dβ, dx)` for [`_beta_cdf`](/lib/internals#EpiAwareADTools._beta_cdf). Shared by every per-backend AD extension so the formulas live in one place:
- `dx = pdf(Beta(α, β), x)`

- `(dα, dβ) = _rib_value_and_partials(x, α, β)[2:3]` directly when `x <= α/(α+β)`; otherwise obtained via the reflection symmetry `I_x(α,β) = 1 - I_{1-x}(β,α)`, so `dα = -(∂I_{1-x}(β,α)/∂(3rd arg))`, `dβ = -(∂I_{1-x}(β,α)/∂(2nd arg))` (the derivation Boik & Robinson-Cox's own reflected-argument identity gives; see the module docstring above [`_rib_f`](/lib/internals#EpiAwareADTools._rib_f)).

The `x <= 0`/`x >= 1` branches return the same constant `(Ω, 0, 0, 0)` / `(Ω, 0, 0, 0)` pair `_beta_cdf` uses for its primal-only path (`Ω = 0` or `1`), matching its early-return behaviour.

EpiAwareADTools._beta_logccdf

```julia
_beta_logccdf(α::Real, β::Real, x::Real) -> Any

```

AD-safe Beta log survival, `log(1 - I_x(α, β))`.

Past the mean of the distribution the survival is the smaller probability, so it is taken as `I_{1-x}(β, α)` through [`_beta_logcdf`](/lib/internals#EpiAwareADTools._beta_logcdf), which stays finite where that probability underflows; below the mean it is `log1p(-I_x(α, β))`, which keeps full relative accuracy when the CDF is small. One function carries both branches so a backend that builds its rule per call sees one call site.

EpiAwareADTools._beta_logccdf_value_and_partials

```julia
_beta_logccdf_value_and_partials(
    α::Real,
    β::Real,
    x::Real
) -> NTuple{4, Any}

```

Primal value and analytical partials `(Ω, dα, dβ, dx)` for [`_beta_logccdf`](/lib/internals#EpiAwareADTools._beta_logccdf): past the mean the partials of `log I_{1-x}(β, α)` mapped back to `(α, β, x)`, below it the partials of `log1p(-I_x(α, β))`, `-(∂I/∂α, ∂I/∂β, f) / (1 - I)`.

EpiAwareADTools._beta_logcdf

```julia
_beta_logcdf(α::Real, β::Real, x::Real) -> Any

```

AD-safe Beta log CDF, `log(I_x(α, β))`, for the case where `I` underflows.

`beta_inc` returns `0` for a small `x` and a large `α`, so `log` of it is `-Inf` while the true value is finite. Where `I` is below the underflow floor this evaluates `log I` from the incomplete-beta series in log space; elsewhere it takes the log of `beta_inc`'s own value. The partials come from [`_beta_logcdf_value_and_partials`](/lib/internals#EpiAwareADTools._beta_logcdf_value_and_partials).

EpiAwareADTools._beta_logcdf_value_and_partials

```julia
_beta_logcdf_value_and_partials(
    α::Real,
    β::Real,
    x::Real
) -> NTuple{4, Any}

```

Primal value and analytical partials `(Ω, dα, dβ, dx)` for [`_beta_logcdf`](/lib/internals#EpiAwareADTools._beta_logcdf).

Where `I` is representable they are the relative derivatives `(∂I/∂α, ∂I/∂β, f) / I` from [`_beta_cdf_value_and_partials`](/lib/internals#EpiAwareADTools._beta_cdf_value_and_partials). Below the underflow floor they come from the log-space series: `dx = α / (x (1 - x) S)`, `dα = log x - 1/α - (ψ(α) - ψ(α + β)) + S_α / S` and `dβ = log(1 - x) - (ψ(β) - ψ(α + β)) + S_β / S`.

EpiAwareADTools._beta_p_series

```julia
_beta_p_series(
    α::Real,
    β::Real,
    x::Real
) -> Tuple{Any, Any, Any}

```

The series `S(α, β, x) = Σ_{n ≥ 0} t_n` in `I_x(α, β) = x^α (1 - x)^β / (α B(α, β)) · S`, with `t_n = Π_{j ≤ n} x (α + β + j - 1) / (α + j)`, and its derivatives in `α` and `β`. Every term is positive.

EpiAwareADTools._dlogQ_da_maxiter

```julia
_dlogQ_da_maxiter(a::Real, z::Real) -> Any

```

Term budget for [`_dlogQ_da_tail_series`](/lib/internals#EpiAwareADTools._dlogQ_da_tail_series), sized to the series rather than fixed.

The terms shrink by `(a - n) / z` per step, so with `δ = z - a` the product falls below `eps` after about `√(2 a log(1 / eps) + δ²) - δ` terms, which grows like `√a`. This budget is `√(72 a + δ²)` plus a margin of `100`, which covers `log(1 / eps) ≤ 36`, with a floor of `2500` and a ceiling of `1_000_000`. Non-finite inputs fall back to the floor.

EpiAwareADTools._dlogQ_da_tail_series

```julia
_dlogQ_da_tail_series(a::Real, z::Real; maxiter) -> Any

```

`∂ log Q(a, z) / ∂a` deep in the right tail, from the large-`z` asymptotic expansion of the unnormalised upper incomplete gamma, `Γ(a, z) = z^{a-1} e^{-z} S` with `S = Σₙ ∏ⱼ₌₁ⁿ (a - j) / zⁿ`, giving

$$\frac{∂ \log Q}{∂a} = \log z - ψ(a) + \frac{S'}{S}$$

`S` and its `a`-derivative `S'` are accumulated by the joint recurrence `tₙ = tₙ₋₁ (a - n) / z`, `sₙ = (sₙ₋₁ (a - n) + tₙ₋₁) / z`, which never divides by `(a - j)` and so is exact when `a` is an integer and the product terminates. The expansion is asymptotic, not convergent: its terms shrink until `n ≈ z - a` and then grow without bound, so the loop stops at that optimal-truncation point, leaving an error of roughly the last included term, `~e^{-(z-a)}`. Both exits watch the combined magnitude `|tₙ| + |sₙ|`, not `tₙ` alone: at integer `a` the value series terminates (`tₙ` hits an exact `0`) while the derivative series `sₙ` keeps contributing, and stopping on `tₙ` there silently truncates `S'`. Used by [`_gamma_logccdf_value_and_partials`](/lib/internals#EpiAwareADTools._gamma_logccdf_value_and_partials) once `Q < √eps(T)` (`~1.5e-8` in Float64): there `z - a ≳ 16` for any shape, so the truncation error is at worst `~1e-7` and falls exponentially with depth, while the exact `∂P/∂a / Q` quotient is _losing_ a digit for every decade `Q` drops (measured against finite differences of the stock `logccdf`, both paths hold `~1e-6` relative error or better at the crossover, the series reaching `~1e-12` once `Q < 1e-10`). The iteration count to the `eps` exit grows like `√a` in the slow geometric regime (`a` large, `z/a` near `1`), so the budget [`_dlogQ_da_maxiter`](/lib/internals#EpiAwareADTools._dlogQ_da_maxiter) grows with the shape instead of capping the sum at a fixed `2500` terms.

EpiAwareADTools._gamma_cdf

```julia
_gamma_cdf(k::Real, θ::Real, x::Real) -> Any

```

AD-safe Gamma CDF, `P(k, x/θ)`.

Primal goes through `SpecialFunctions.gamma_inc` for every `Real` subtype it supports (`Float64`, `Float32`, `BigFloat`) — same path the non-AD hot path uses, full accuracy across all `z/a` regimes. AD coverage is supplied by per-backend extensions:
- `EpiAwareADToolsChainRulesCoreExt` defines the reverse-mode `rrule` and forward-mode `frule` (analytical partials, primal via `gamma_inc`).

- `EpiAwareADToolsMooncakeExt` lifts both the rrule and frule into Mooncake (reverse and forward mode).

- `EpiAwareADToolsReverseDiffExt` lifts the rrule into ReverseDiff.

- `EpiAwareADToolsForwardDiffExt` defines `Dual` methods on `_gamma_cdf` directly (forward-mode dispatches on argument types, not via ChainRules).

The α-partial that `gamma_inc`'s `ChainRule` leaves as `@not_implemented` is supplied by [`_grad_p_a_series`](/lib/internals#EpiAwareADTools._grad_p_a_series), following the series form Moore (1982) introduced as Algorithm AS 187 and that Stan (`grad_reg_inc_gamma`) and JAX (`igamma_grad_a`) both use. This whole machinery stands in for a differentiable `gamma_inc` upstream and is deleted once that exists.

EpiAwareADTools._gamma_cdf_value_and_partials

```julia
_gamma_cdf_value_and_partials(
    k::Real,
    θ::Real,
    x::Real
) -> NTuple{4, Any}

```

Primal value and analytical partials `(Ω, dk, dθ, dx)` for [`_gamma_cdf`](/lib/internals#EpiAwareADTools._gamma_cdf). Shared by every per-backend AD extension so the formulas live in one place:
- `dx = pdf(Gamma(k, θ), x)`

- `dθ = -(x/θ) · dx`

- `dk = _grad_p_a_series(k, x/θ)`

The non-positive-`x` branch returns zeros for the primal and all three partials, matching `_gamma_cdf`'s early-return behaviour.

EpiAwareADTools._gamma_logQ

```julia
_gamma_logQ(a::Real, z::Real) -> Tuple{Any, Any}

```

Accurate `log(Q(a, z))`, the log of the regularised UPPER incomplete gamma `Q(a, z) = 1 - P(a, z)`, for [`_gamma_logccdf`](/lib/internals#EpiAwareADTools._gamma_logccdf) and its value-and-partials companion.

`SpecialFunctions.gamma_inc` returns `(P, Q)` from independent series/continued-fraction evaluations rather than by subtracting `P` from `1`, so its own `Q` output stays a representable, accurate value far beyond where `log1p(-P)` underflows — `P` rounds to exactly `1` in the working float type well before `Q` itself underflows to `0`. `log(Q)` is read directly from that output while it stays representable; once `Q` itself underflows, the log-space form `loggamma(a, z) - loggamma(a)` (the log of the _unnormalised_ upper incomplete gamma over `log Γ(a)`, itself finite far beyond that point) takes over. This mirrors the branch structure `StatsFuns._gammalogccdf` uses for the stock (non-differentiable) evaluator, so the two agree at implementation tolerance across the whole domain rather than only where `log1p(-P)` happens to hold up.

Returns `(log(Q), Q)`, with `Q` taken straight from `gamma_inc` rather than recovered as `exp(log(Q))` — exponentiating costs `|log Q| * eps` relative error and lands in the subnormals well before `gamma_inc`'s own `Q` does — so [`_gamma_logccdf_value_and_partials`](/lib/internals#EpiAwareADTools._gamma_logccdf_value_and_partials) can divide by the accurate survival.

EpiAwareADTools._gamma_logccdf

```julia
_gamma_logccdf(k::Real, θ::Real, x::Real) -> Any

```

AD-safe Gamma log survival, `log(Q(k, x/θ))` — the analogue of [`_gamma_cdf`](/lib/internals#EpiAwareADTools._gamma_cdf) for the log-space survival rather than the CDF.

Unlike the naive `log1p(-_gamma_cdf(k, θ, x))`, this never forms the CDF as a literal float and subtracts it from `1`: [`_gamma_logQ`](/lib/internals#EpiAwareADTools._gamma_logQ) reads the survival from `SpecialFunctions.gamma_inc`'s own second output, computed independently of the CDF, so precision survives far into the right tail where the CDF itself has already rounded to exactly `1`. AD coverage follows the same per-backend pattern as `_gamma_cdf`: [`_gamma_logccdf_value_and_partials`](/lib/internals#EpiAwareADTools._gamma_logccdf_value_and_partials) supplies the shared primal and partials the ChainRules rule, the ForwardDiff `Dual` methods, and the Enzyme rule all consume.

EpiAwareADTools._gamma_logccdf_value_and_partials

```julia
_gamma_logccdf_value_and_partials(
    k::Real,
    θ::Real,
    x::Real
) -> NTuple{4, Any}

```

Primal value and analytical partials `(Ω, dk, dθ, dx)` for [`_gamma_logccdf`](/lib/internals#EpiAwareADTools._gamma_logccdf).

The partials of a _log_ survival are relative derivatives, and for a Gamma they converge to finite, non-zero limits in the deep tail — `-dx` is the hazard rate, which tends to `1/θ` — so they must stay accurate past the point where `Q` itself underflows. `dx` and `dθ` both reduce to the ratio `f/Q` and are formed fully in log space as `exp(logpdf - Ω)`, well conditioned to arbitrary tail depth. `dk` divides [`_grad_p_a_series`](/lib/internals#EpiAwareADTools._grad_p_a_series)'s `∂P/∂a` by `gamma_inc`'s own accurately-computed `Q` (returned alongside `Ω` by [`_gamma_logQ`](/lib/internals#EpiAwareADTools._gamma_logQ), never recovered as `exp(Ω)`) until [`_use_dlogQ_tail`](/lib/internals#EpiAwareADTools._use_dlogQ_tail) says the asymptotic [`_dlogQ_da_tail_series`](/lib/internals#EpiAwareADTools._dlogQ_da_tail_series) is the more accurate: the naive quotient loses relative accuracy as `Q` falls, by about `eps(T) a / Q`, and flips sign entirely by `Q ≈ 1e-16` in Float64, while the series' error depends on `z - a` and not on the shape. A large shape therefore reaches the series at a much larger `Q` than a small one, and `Q < √eps(T)` always does. The type-relative threshold keeps a BigFloat caller on the exact quotient to the depth its precision genuinely supports. At reduced precision (Float32) the two paths cross at a higher error floor, so `dk` carries `~1e-5` relative error in the transition band — a documented limit rather than a tunable. Every backend receives finite, accurate gradients across the whole tail.

The `x <= 0` branch returns the same constant `(0, 0, 0, 0)` [`_gamma_cdf_value_and_partials`](/lib/internals#EpiAwareADTools._gamma_cdf_value_and_partials) uses for its primal-only path, since `log(Q(k, 0)) = log(1) = 0`.

EpiAwareADTools._gamma_logcdf

```julia
_gamma_logcdf(k::Real, θ::Real, x::Real) -> Any

```

AD-safe Gamma log CDF, `log(P(k, x/θ))`, the left-tail companion to [`_gamma_logccdf`](/lib/internals#EpiAwareADTools._gamma_logccdf).

`SpecialFunctions.gamma_inc` underflows to `P = 0` for a small `x/θ` and a large shape, so `log(P)` is `-Inf` while the true value is finite. Where `P` is below the underflow floor this evaluates `log P` from the lower-gamma series in log space; elsewhere it takes the log of `gamma_inc`'s own `P`. AD coverage follows the pattern of [`_gamma_cdf`](/lib/internals#EpiAwareADTools._gamma_cdf): [`_gamma_logcdf_value_and_partials`](/lib/internals#EpiAwareADTools._gamma_logcdf_value_and_partials) supplies the primal and the partials that every backend's rule consumes.

EpiAwareADTools._gamma_logcdf_value_and_partials

```julia
_gamma_logcdf_value_and_partials(
    k::Real,
    θ::Real,
    x::Real
) -> NTuple{4, Any}

```

Primal value and analytical partials `(Ω, dk, dθ, dx)` for [`_gamma_logcdf`](/lib/internals#EpiAwareADTools._gamma_logcdf).

Where `P` is representable the partials are the relative derivatives of the CDF: `dx` is `pdf / P` formed in log space, `dθ = -(x/θ) dx`, and `dk` divides [`_grad_p_a_series`](/lib/internals#EpiAwareADTools._grad_p_a_series)'s `∂P/∂a` by `P`. Below the underflow floor `P` is not representable, so the partials come from the log-space series instead: `dx = k / (x S)`, `dθ = -k / (θ S)` and `dk = log(z) - ψ(k + 1) + (∂S/∂k) / S` with `z = x/θ`.

EpiAwareADTools._gamma_p_series

```julia
_gamma_p_series(a::Real, z::Real) -> Tuple{Any, Any}

```

The series `S(a, z) = Σ_{n ≥ 0} z^n / ((a + 1)_n)` in `P(a, z) = z^a e^{-z} / Γ(a + 1) · S(a, z)`, and its derivative `∂S/∂a`. Every term is positive, so the sum is exact to rounding. It converges fast for `z` below `a`, which is the only regime where `P` is small enough to need it.

EpiAwareADTools._grad_p_a_maxiter

```julia
_grad_p_a_maxiter(a::Real, z::Real, rtol::Real) -> Any

```

Term budget for [`_grad_p_a_series`](/lib/internals#EpiAwareADTools._grad_p_a_series), sized to the series rather than fixed.

The terms `z^n / Γ(a + n + 1)` grow while `n < z - a` and decay after, by a factor `z / (a + n) ≈ 1 - m / z` at `m` terms past that peak, so the log of the term falls by about `m^2 / (2z)`. Converging to a relative `rtol` therefore takes about

$$(z - a)_+ + \sqrt{2 z \log(1 / \mathrm{rtol})}$$

terms, which grows like `√a` along `z ≈ a`. Half again the decay estimate is carried as margin. A fixed budget of 10,000 is exhausted above shape `~4e5` and truncates the sum silently, costing 5% relative accuracy at shape `1e6` and all of it by `1e7`.

The floor of 10,000 terms applies to every shape below `~4e5`. The ceiling bounds the worst case at a few milliseconds and binds only above shape `~4e8`. Non-finite inputs fall back to the floor rather than throwing on the `Int` conversion; the series' own `z <= 0` guard and the underflow of `term` handle the degenerate arguments themselves.

EpiAwareADTools._grad_p_a_series

```julia
_grad_p_a_series(a::Real, z::Real; rtol, maxiter) -> Any

```

Partial of the regularised lower incomplete gamma with respect to the shape parameter — the term `SpecialFunctions.gamma_inc` leaves as `@not_implemented` in its `ChainRule`. Computed by term-by-term differentiation of the Tricomi absolutely-convergent series for `P(a, z) = z^a e^{-z} Σ_{n ≥ 0} z^n / Γ(a + n + 1)`:

$$\frac{\partial P(a, z)}{\partial a}
    = \log(z)\, P(a, z) -
      z^a e^{-z} \sum_{n \geq 0}
        \frac{\psi(a + n + 1)\, z^n}{\Gamma(a + n + 1)}$$

with `ψ(a + n + 1) = ψ(a + n) + 1 / (a + n)` propagated alongside the term recurrence `term_{n+1} = term_n · z / (a + n + 1)`. Used by the reverse-mode rule in `EpiAwareADToolsChainRulesCoreExt` and by the forward-mode `Dual` methods in `EpiAwareADToolsForwardDiffExt`.

This is the analytic α-partial the upstream `gamma_inc` `ChainRule` should eventually supply: `SpecialFunctions.jl` has an open request to implement the shape-parameter partial for `gamma_inc` as a convergent series. The helper is deleted once that rule lands.

**Accuracy**

The two sums differ by far less than either is worth: `log(z) P` stays `O(log z)` while `∂P/∂a` falls away as `P` saturates, reaching `1e-8` by survival `Q ≈ 3e-7` at shape `1e5`. The closing subtraction therefore discards most of the working precision, and the rounding of the `Θ(√a)` terms accumulates on top of that. Measured against a 512-bit evaluation of the same series, the relative error is

| shape `a` | `Q ≈ 0.5` | `Q ≈ 1e-3` | `Q ≈ 3e-7` |
| ---------:| ---------:| ----------:| ----------:|
|     `1e3` |   `4e-13` |    `5e-11` |     `5e-8` |
|     `1e5` |   `8e-12` |    `5e-10` |     `2e-6` |
|     `1e7` |   `8e-10` |     `1e-7` |     `1e-4` |

Absolute accuracy holds throughout — `∂P/∂a` itself is `O(1e-8)` in the worst column — so a `_gamma_cdf` gradient is unaffected. The relative error matters only to [`_gamma_logccdf_value_and_partials`](/lib/internals#EpiAwareADTools._gamma_logccdf_value_and_partials), which divides by `Q`, and only in the band above its `√eps` switchover — a shape whose coefficient of variation is under 3%. What is left is a property of this series rather than of the implementation, and a tighter loop cannot reach it. The cheap route to it is not a uniform (Temme) expansion but [`_dlogQ_da_tail_series`](/lib/internals#EpiAwareADTools._dlogQ_da_tail_series), which is already several orders of magnitude better than the quotient wherever `z - a` is large, well before the `√eps` switchover hands over to it.

`maxiter` defaults to [`_grad_p_a_maxiter`](/lib/internals#EpiAwareADTools._grad_p_a_maxiter) rather than a fixed count so the series always runs to its own convergence: the term count grows like `√a`, so any fixed count silently truncates at large shape.

**References**

The series + digamma-recurrence form is Moore (1982), "Algorithm AS 187: Derivatives of the Incomplete Gamma Integral", _Applied Statistics_ 31:330-335. The same construction is used by Stan (`stan/math/prim/fun/grad_reg_inc_gamma.hpp`) and JAX (`jax._src.scipy.special.random_gamma_grad` / `igamma_grad_a`) for the shape derivative of the regularised lower incomplete gamma.

EpiAwareADTools._rib_f

```julia
_rib_f(x::Real, p::Real, q::Real) -> Any

```

Continued-fraction coefficients and their `p`/`q`-partials for the regularised incomplete beta function `I_x(p, q)` — the shape-parameter derivatives `SpecialFunctions.beta_inc` leaves unimplemented, the `beta_inc` analogue of [`_grad_p_a_series`](/lib/internals#EpiAwareADTools._grad_p_a_series) for `gamma_inc`.

Follows the continued-fraction form Boik & Robinson-Cox (1998) derive for `I_x(p, q)` and its `p`/`q` partials (their equations for `a_n`, `b_n` and the corresponding `∂a_n/∂p`, `∂a_n/∂q`, `∂b_n/∂p`, `∂b_n/∂q`), evaluated via the standard modified Lentz-style two-term recurrence

$$A_n = A_{n-2} a_n + A_{n-1} b_n, \qquad B_n = B_{n-2} a_n + B_{n-1} b_n,
\qquad I_x(p,q) = K \cdot \lim_{n\to\infty} A_n / B_n$$

with `K = x^p (1-x)^{q-1} / (p B(p,q))`, differentiated term-by-term so `dA_n`, `dB_n` accumulate alongside `A_n`, `B_n` in the same pass. Valid for `x ≤ p/(p+q)`; the complementary regime uses the symmetry `I_x(p,q) = 1 - I_{1-x}(q,p)` (and correspondingly for the partials), applied in [`_beta_cdf_value_and_partials`](/lib/internals#EpiAwareADTools._beta_cdf_value_and_partials).

**References**

Boik, R. J., & Robinson-Cox, J. F. (1998). "Derivatives of the Incomplete Beta Function." _Journal of Statistical Software_, 3(1), 1-20. The recurrence structure (coefficients `a_n`/`b_n` and their partials) follows the reference C implementation in Caner Türkmen's [betaincder](https://github.com/canerturkmen/betaincder) (MIT licensed), ported here to Julia with a 1000-term default ceiling this package's own test suite validates against the paper's published table and against `SpecialFunctions.beta_inc` for widely disparate `p`/`q` near the `x` boundary, where fewer terms converge too slowly for full precision (the upstream 100-term default left both the primal and the partials under-converged there).

EpiAwareADTools._skellam_cdf

```julia
_skellam_cdf(μ1::Real, μ2::Real, k::Integer) -> Any

```

```julia
_skellam_cdf(μ1::Real, μ2::Real, k::Integer) -> Any

```

Internal AD primitive for `cdf(Skellam(μ1, μ2), k)` with integer `k`.

EpiAwareADTools._skellam_cdf_value_and_partials

```julia
_skellam_cdf_value_and_partials(
    μ1::Real,
    μ2::Real,
    k::Integer
) -> Tuple{Any, Any, Any}

```

```julia
_skellam_cdf_value_and_partials(
    μ1::Real,
    μ2::Real,
    k::Integer
) -> Tuple{Any, Any, Any}

```

Evaluate `cdf(Skellam(μ1, μ2), k)` and its exact partial derivatives `(∂F/∂μ1, ∂F/∂μ2)` for integer `k`.

EpiAwareADTools._t_ccdf

```julia
_t_ccdf(ν::Real, x::Real) -> Any

```

AD-safe Student-t survival $1 - F_ν(x)$, the reflection of [`_t_cdf`](/lib/internals#EpiAwareADTools._t_cdf): the Student-t is symmetric, so the survival at `x` is the CDF at `-x` and inherits its small-tail accuracy unchanged.

EpiAwareADTools._t_cdf

```julia
_t_cdf(ν::Real, x::Real) -> Any

```

AD-safe Student-t CDF $F_ν(x)$, composed over [`_beta_cdf`](/lib/internals#EpiAwareADTools._beta_cdf).

The smaller of the two tails is always the one evaluated: $I/2$ below zero and $1 - I/2$ above it, with `I` the regularised incomplete beta [`_t_tail`](/lib/internals#EpiAwareADTools._t_tail) returns. Both the branch test and the `x == 0` guard read [`primal`](/lib/public#EpiAwareADTools.primal) rather than the argument itself, because ForwardDiff's `==` and `iszero` compare a `Dual`'s partials as well and a seeded zero therefore tests unequal to `0`.

At `x == 0` the beta argument $ν/(ν + x^2)$ sits at 1, where `_beta_cdf`'s x-partial diverges while the inner derivative $-2νx/(ν + x^2)^2$ is exactly zero, so the chain rule asks for `0 * Inf`. Since $F_ν(0) = 1/2$ for every `ν`, the guard returns that constant plus a term linear in `x` carrying the true x-partial $f_ν(0)$: `x`'s primal is zero, so the value is untouched and the ν-partial stays the correct zero.

**Arguments**
- `ν`: degrees of freedom.

- `x`: the evaluation point.

EpiAwareADTools._t_logccdf

```julia
_t_logccdf(ν::Real, x::Real) -> Any

```

AD-safe Student-t log survival $\log(1 - F_ν(x))$, the reflection of [`_t_logcdf`](/lib/internals#EpiAwareADTools._t_logcdf).

EpiAwareADTools._t_logcdf

```julia
_t_logcdf(ν::Real, x::Real) -> Any

```

AD-safe Student-t log CDF $\log F_ν(x)$.

Below zero this is the log of the directly computed small tail, so it stays finite and accurate arbitrarily deep into the left tail. Above zero the CDF is at least $1/2$ and `log1p(-tail)` reads it off the same small tail, so neither side ever reconstructs a small number as a difference of two large ones. The `x == 0` guard defers to [`_t_cdf`](/lib/internals#EpiAwareADTools._t_cdf) for the reason set out there.

**Arguments**
- `ν`: degrees of freedom.

- `x`: the evaluation point.

EpiAwareADTools._t_pdf_at_zero

```julia
_t_pdf_at_zero(ν::Real) -> Any

```

The Student-t density at the origin, $f_ν(0) = 1 / (\sqrt{ν} B(ν/2, 1/2))$.

Kept in the same beta parameterisation as [`_t_tail`](/lib/internals#EpiAwareADTools._t_tail), and used only by [`_t_cdf`](/lib/internals#EpiAwareADTools._t_cdf)'s `x == 0` guard, which needs the finite x-partial the incomplete-beta composition cannot supply there.

EpiAwareADTools._t_tail

```julia
_t_tail(ν::Real, x::Real) -> Any

```

The smaller Student-t tail $P(T_ν \le -|x|)$, read straight off the regularised incomplete beta as

$$P(T_ν \le -|x|) = \tfrac{1}{2} I_{ν/(ν + x^2)}(ν/2, 1/2).$$

Composed over [`_beta_cdf`](/lib/internals#EpiAwareADTools._beta_cdf) rather than carrying rules of its own, so every backend that covers `_beta_cdf` — the ChainRulesCore `rrule`/`frule`, the ReverseDiff and Mooncake lifts of those, the ForwardDiff `Dual` methods, and the direct Enzyme rule — differentiates straight through this composition.

The identity is even in `x`, so the same expression serves the lower tail at a negative `x` and the survival at a positive one. Reading the small tail directly, rather than reconstructing it as $1 - F$, is what keeps [`_t_logcdf`](/lib/internals#EpiAwareADTools._t_logcdf) accurate deep into the tail: at `ν = 5` and `x = -1e8` the direct value agrees with the incomplete beta's own small-argument asymptote to nine significant figures, where the stock evaluator has already lost all but the first.

EpiAwareADTools._use_dlogQ_tail

```julia
_use_dlogQ_tail(a::Real, z::Real, Q::Real) -> Any

```

Whether `∂ log Q / ∂a` should come from [`_dlogQ_da_tail_series`](/lib/internals#EpiAwareADTools._dlogQ_da_tail_series) rather than the quotient `-∂P/∂a / Q`.

The quotient's relative error grows like `eps(T) a / Q`: the series for `∂P/∂a` carries an absolute rounding error that `Q` does not dilute. The asymptotic series truncates with relative error about `exp(-(z - a))`, whatever the shape. The series is used once its error is the smaller, so a large shape reaches it at a much larger `Q` than a small one: at `Q = 1e-3` the quotient is better at shape `1` (`z - a = 5.9`) and the series is better from shape `1e3` (`z - a ≈ 98`). Below `Q = √eps(T)` the quotient is never used, because it loses its sign well before `Q` underflows.

EpiAwareADTools.matrix_exp_frechet

```julia
matrix_exp_frechet(
    A::AbstractMatrix{<:Real},
    E::AbstractMatrix{<:Real}
) -> Any

```

```julia
matrix_exp_frechet(A, E)
```

The Fréchet derivative of [`matrix_exp`](/lib/public#EpiAwareADTools.matrix_exp) at `A` in the direction `E`: the upper-right block of `exp([A E; 0 A])`.

With `A'` and a cotangent `Ȳ` it is the adjoint, so one routine gives both the forward and the reverse rule. The derivative is linear in `E`, so `E` is divided by its largest entry before the exponential and multiplied back after. That keeps a very large direction or cotangent from forcing extra squarings.

**Examples**

```julia
julia> using EpiAwareADTools

julia> EpiAwareADTools.matrix_exp_frechet([0.0 0.0; 0.0 0.0], [1.0 2.0; 3.0 4.0])
2×2 Matrix{Float64}:
 1.0  2.0
 3.0  4.0
```

EpiAwareADTools.matrix_expm1

```julia
matrix_expm1(A::AbstractMatrix{<:Real}) -> Any

```

```julia
matrix_expm1(A)
```

`exp(A) - I` without the cancellation of subtracting the identity.

The Taylor series starts at the linear term, and each squaring uses `expm1(2B) = 2 expm1(B) + expm1(B)^2`. This keeps the left tail of a phase-type CDF accurate, where `matrix_exp(A) - I` loses every digit. Its derivative equals that of [`matrix_exp`](/lib/public#EpiAwareADTools.matrix_exp).

**Examples**

```julia
julia> using EpiAwareADTools

julia> EpiAwareADTools.matrix_expm1([0.0 1.0; 0.0 0.0])
2×2 Matrix{Float64}:
 0.0  1.0
 0.0  0.0
```
