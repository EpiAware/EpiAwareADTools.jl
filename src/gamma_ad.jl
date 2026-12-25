@doc raw"""
Term budget for [`_grad_p_a_series`](@ref), sized to the series rather
than fixed.

The terms `z^n / Γ(a + n + 1)` grow while `n < z - a` and decay after,
by a factor `z / (a + n) ≈ 1 - m / z` at `m` terms past that peak, so
the log of the term falls by about `m^2 / (2z)`. Converging to a
relative `rtol` therefore takes about

```math
(z - a)_+ + \sqrt{2 z \log(1 / \mathrm{rtol})}
```

terms, which grows like `√a` along `z ≈ a`. Half again the decay
estimate is carried as margin. A fixed budget of 10,000 is exhausted
above shape `~4e5` and truncates the sum silently, costing 5% relative
accuracy at shape `1e6` and all of it by `1e7`.

The floor of 10,000 terms applies to every shape below `~4e5`. The
ceiling bounds the worst case at a few milliseconds and binds only above
shape `~4e8`. Non-finite inputs fall back to the floor rather than
throwing on the `Int` conversion; the series' own `z <= 0` guard and the
underflow of `term` handle the degenerate arguments themselves.
"""
function _grad_p_a_maxiters(a::Real, z::Real, rtol::Real)
    ap = primal(a)
    zp = primal(z)
    rp = primal(rtol)
    peak = max(zp - ap, zero(zp - ap))
    decay = sqrt(2 * zp * max(-log(rp), one(rp)))
    n = peak + 3 * decay / 2 + 50
    isfinite(n) || return 10_000
    n <= 10_000 && return 10_000
    n >= 1_000_000 && return 1_000_000
    return ceil(Int, n)
end

@doc raw"""
Partial of the regularised lower incomplete gamma with respect to the
shape parameter — the term `SpecialFunctions.gamma_inc` leaves as
`@not_implemented` in its `ChainRule`. Computed by term-by-term
differentiation of the Tricomi absolutely-convergent series for
`P(a, z) = z^a e^{-z} Σ_{n ≥ 0} z^n / Γ(a + n + 1)`:

```math
\frac{\partial P(a, z)}{\partial a}
    = \log(z)\, P(a, z) -
      z^a e^{-z} \sum_{n \geq 0}
        \frac{\psi(a + n + 1)\, z^n}{\Gamma(a + n + 1)}
```

with `ψ(a + n + 1) = ψ(a + n) + 1 / (a + n)` propagated alongside the
term recurrence `term_{n+1} = term_n · z / (a + n + 1)`. Used by the
reverse-mode rule in `EpiAwareADToolsChainRulesCoreExt` and by the
forward-mode `Dual` methods in `EpiAwareADToolsForwardDiffExt`.

This is the analytic α-partial the upstream `gamma_inc` `ChainRule`
should eventually supply: `SpecialFunctions.jl` has an open request to
implement the shape-parameter partial for `gamma_inc` as a convergent series.
The helper is deleted once that rule lands.

# Accuracy

The two sums differ by far less than either is worth: `log(z) P` stays
`O(log z)` while `∂P/∂a` falls away as `P` saturates, reaching `1e-8` by
survival `Q ≈ 3e-7` at shape `1e5`. The closing subtraction therefore
discards most of the working precision, and the rounding of the `Θ(√a)`
terms accumulates on top of that. Measured against a 512-bit evaluation
of the same series, the relative error is

| shape `a` | `Q ≈ 0.5` | `Q ≈ 1e-3` | `Q ≈ 3e-7` |
|---|---|---|---|
| `1e3` | `4e-13` | `5e-11` | `5e-8` |
| `1e5` | `8e-12` | `5e-10` | `2e-6` |
| `1e7` | `8e-10` | `1e-7` | `1e-4` |

Absolute accuracy holds throughout — `∂P/∂a` itself is `O(1e-8)` in the
worst column — so a `_gamma_cdf` gradient is unaffected. The relative
error matters only to [`_gamma_logccdf_value_and_partials`](@ref), which
divides by `Q`, and only in the band above its `√eps` switchover — a
shape whose coefficient of variation is under 3%.
What is left is a property of this series rather than of the
implementation, and a tighter loop cannot reach it. The cheap route to
it is not a uniform (Temme) expansion but
[`_dlogQ_da_tail_series`](@ref), which is already several orders of
magnitude better than the quotient wherever `z - a` is large, well
before the `√eps` switchover hands over to it.

`maxiters` defaults to [`_grad_p_a_maxiters`](@ref) rather than a fixed
count so the series always runs to its own convergence: the term count
grows like `√a`, so any fixed count silently truncates at large shape.

# References

The series + digamma-recurrence form is Moore (1982), "Algorithm AS
187: Derivatives of the Incomplete Gamma Integral", *Applied
Statistics* 31:330-335. The same construction is used by Stan
(`stan/math/prim/fun/grad_reg_inc_gamma.hpp`) and JAX
(`jax._src.scipy.special.random_gamma_grad` / `igamma_grad_a`) for the
shape derivative of the regularised lower incomplete gamma.
"""
function _grad_p_a_series(
        a::Real, z::Real; rtol::Real = 1.0e-14,
        maxiters::Int = _grad_p_a_maxiters(a, z, rtol)
    )
    z <= 0 && return zero(a) * zero(z)
    log_term0 = a * log(z) - z - loggamma(a + 1)
    term = exp(log_term0)
    psi = digamma(a + 1)
    P = term
    S = term * psi
    for n in 1:maxiters
        term *= z / (a + n)
        psi += 1 / (a + n)
        P += term
        S += term * psi
        abs(term * psi) <= rtol * abs(S) &&
            abs(term) <= rtol * abs(P) && break
    end
    return log(z) * P - S
end

# Below this time `x / θ` can be subnormal, where the derivative of its log,
# the inverse, overflows. A `Gamma`, `Erlang` or `Weibull` law takes such a
# time as this one, for its gradient and for its density.
function _normal_point(θ::Real, x::Real)
    v = _plain(x)
    T = typeof(float(v))
    0 < v < floatmin(T) * max(1, _plain(θ)) || return x
    # `primal`, so that the floor passes no derivative back to the scale.
    return oftype(float(x), floatmin(T) * max(1, primal(θ)))
end

# The time a `Weibull` law takes: the time itself but at the extremes, which
# are handled out of line so that the usual call stays small.
@inline function _weibull_point(θ::Real, α::Real, x::Real)
    v = _plain(x)
    s = _plain(θ)
    # `log(r) <= r - 1`, so no power overflows while `α (r - 1) <= 500`.
    v > 1.0e-30 && _plain(α) * (v - s) <= 500 * s && return x
    return _extreme_weibull_point(θ, α, x)
end

# Far above its scale a `Weibull` law has all its mass below the time, and
# `(x / θ)^α` overflows, as does its derivative. A time that far out is taken
# as one where the power is large but finite.
@noinline function _extreme_weibull_point(θ::Real, α::Real, x::Real)
    y = _normal_point(θ, x)
    shape = primal(α)
    most = primal(θ) * exp((600 - log(max(1, shape))) / shape)
    return most < _plain(y) < Inf ? oftype(float(y), most) : y
end

@doc """
AD-safe Gamma CDF, `P(k, x/θ)`.

Primal goes through `SpecialFunctions.gamma_inc` for every `Real`
subtype it supports (`Float64`, `Float32`, `BigFloat`) — same path the
non-AD hot path uses, full accuracy across all `z/a` regimes. AD
coverage is supplied by per-backend extensions:

- `EpiAwareADToolsChainRulesCoreExt` defines the reverse-mode `rrule`
  and forward-mode `frule` (analytical partials, primal via `gamma_inc`).
- `EpiAwareADToolsMooncakeExt` lifts both the rrule and frule into
  Mooncake (reverse and forward mode).
- `EpiAwareADToolsReverseDiffExt` lifts the rrule into ReverseDiff.
- `EpiAwareADToolsForwardDiffExt` defines `Dual` methods on `_gamma_cdf`
  directly (forward-mode dispatches on argument types, not via ChainRules).

The α-partial that `gamma_inc`'s `ChainRule` leaves as
`@not_implemented` is supplied by [`_grad_p_a_series`](@ref), following
the series form Moore (1982) introduced as Algorithm AS 187 and that
Stan (`grad_reg_inc_gamma`) and JAX (`igamma_grad_a`) both use. This
whole machinery stands in for a differentiable `gamma_inc` upstream
and is deleted once that exists.
"""
function _gamma_cdf(k::Real, θ::Real, x::Real)
    x <= 0 && return zero(k) * zero(θ) * zero(x)
    kp, zp = promote(k, x / θ)
    return first(gamma_inc(kp, zp))
end

# Whether `x / θ` overflows, as at an infinite `x` or a scale that has
# underflowed. The law is then all below `x`, and no partial is left.
# `== Inf` rather than `isinf`, which costs Mooncake more.
_beyond_scale(θ::Real, x::Real) = _plain(x) > 0 && _plain(x) / _plain(θ) == Inf

@doc """
Primal value and analytical partials `(Ω, dk, dθ, dx)` for
[`_gamma_cdf`](@ref). Shared by every per-backend AD extension so the
formulas live in one place:

- `dx = pdf(Gamma(k, θ), x)`
- `dθ = -(x/θ) · dx`
- `dk = _grad_p_a_series(k, x/θ)`

The non-positive-`x` branch returns zeros for the primal and all three
partials, matching `_gamma_cdf`'s early-return behaviour.
"""
function _gamma_cdf_value_and_partials(k::Real, θ::Real, x::Real)
    y = _normal_point(θ, x)
    if y !== x
        _, dk, dθ, dx = _gamma_cdf_value_and_partials(k, θ, y)
        return (_gamma_cdf(k, θ, x), dk, dθ, dx)
    end
    if _beyond_scale(θ, x)
        T = float(promote_type(typeof(k), typeof(θ), typeof(x)))
        z = zero(T)
        return (one(T), z, z, z)
    end
    if x <= 0
        T = float(promote_type(typeof(k), typeof(θ), typeof(x)))
        z = zero(T)
        return (z, z, z, z)
    end
    z = x / θ
    Ω = _gamma_cdf(k, θ, x)
    f = pdf(Gamma(k, θ), x)
    dk = _grad_p_a_series(k, z)
    dθ = -(x / θ) * f
    dx = f
    return (Ω, dk, dθ, dx)
end

@doc raw"""
Accurate `log(Q(a, z))`, the log of the regularised UPPER incomplete gamma
`Q(a, z) = 1 - P(a, z)`, for [`_gamma_logccdf`](@ref) and its
value-and-partials companion.

`SpecialFunctions.gamma_inc` returns `(P, Q)` from independent
series/continued-fraction evaluations rather than by subtracting `P` from
`1`, so its own `Q` output stays a representable, accurate value far beyond
where `log1p(-P)` underflows — `P` rounds to exactly `1` in the working
float type well before `Q` itself underflows to `0`. `log(Q)` is read
directly from that output while it stays representable; once `Q` itself
underflows, it is `z^(a-1) e^(-z) S / Γ(a)`, with `S` from
`_upper_gamma_tail_series`. `SpecialFunctions.loggamma(a, z)` throws
there for a large shape.

Returns `(log(Q), Q)`, with `Q` taken straight from `gamma_inc` rather than
recovered as `exp(log(Q))` — exponentiating costs `|log Q| * eps` relative
error and lands in the subnormals well before `gamma_inc`'s own `Q` does —
so [`_gamma_logccdf_value_and_partials`](@ref) can divide by the accurate
survival.
"""
function _gamma_logQ(a::Real, z::Real)
    l, u = gamma_inc(a, z)
    if u < floatmin(typeof(u))
        T = typeof(float(z))
        isinf(z) && return T(-Inf), u
        # `Float32` terms of size `a log z` cancel, so work in `Float64`.
        W = promote_type(Float64, typeof(float(a)), T)
        at, zt = W(a), W(z)
        S, _ = _upper_gamma_tail_series(at, zt)
        return T(logpdf(Gamma(at, one(W)), zt) + log(S)), u
    elseif u < 0.7
        return log(u), u
    else
        return log1p(-l), u
    end
end

@doc """
AD-safe Gamma log survival, `log(Q(k, x/θ))` — the analogue of
[`_gamma_cdf`](@ref) for the log-space survival rather than the CDF.

Unlike the naive `log1p(-_gamma_cdf(k, θ, x))`, this never forms the CDF as a
literal float and subtracts it from `1`: [`_gamma_logQ`](@ref) reads the
survival from `SpecialFunctions.gamma_inc`'s own second output, computed
independently of the CDF, so precision survives far into the right tail
where the CDF itself has already rounded to exactly `1`. AD coverage
follows the same per-backend pattern as `_gamma_cdf`:
[`_gamma_logccdf_value_and_partials`](@ref) supplies the shared primal and
partials the ChainRules rule, the ForwardDiff `Dual` methods, and the Enzyme
rule all consume.
"""
function _gamma_logccdf(k::Real, θ::Real, x::Real)
    x <= 0 && return zero(k) * zero(θ) * zero(x)
    kp, zp = promote(k, x / θ)
    return first(_gamma_logQ(kp, zp))
end

# Evaluate `(log(Q), Q)` via `_gamma_logQ` on plain floats (reading `Q`
# straight from `gamma_inc` to avoid `exp(log(Q))` rounding) and via the
# AD-differentiable `_gamma_logccdf` when any argument carries an AD wrapper
# such as an inner `ForwardDiff.Dual` during higher-order differentiation.
function _gamma_logQ_pair(k::Real, θ::Real, x::Real)
    return _gamma_logQ_pair(
        float(promote_type(typeof(k), typeof(θ), typeof(x))), k, θ, x
    )
end
function _gamma_logQ_pair(
        ::Type{T}, k::Real, θ::Real, x::Real
    ) where {T <: AbstractFloat}
    return _gamma_logQ(T(k), T(x) / T(θ))
end
function _gamma_logQ_pair(::Type{<:Real}, k::Real, θ::Real, x::Real)
    Ω = _gamma_logccdf(k, θ, x)
    return Ω, exp(Ω)
end

@doc """
Primal value and analytical partials `(Ω, dk, dθ, dx)` for
[`_gamma_logccdf`](@ref).

The partials of a *log* survival are relative derivatives, and for a Gamma
they converge to finite, non-zero limits in the deep tail — `-dx` is the
hazard rate, which tends to `1/θ` — so they must stay accurate past the
point where `Q` itself underflows. `dx` and `dθ` both reduce to the ratio
`f/Q` and are formed fully in log space as `exp(logpdf - Ω)`, well
conditioned to arbitrary tail depth. `dk` divides
[`_grad_p_a_series`](@ref)'s `∂P/∂a` by `gamma_inc`'s own
accurately-computed `Q` (returned alongside `Ω` by [`_gamma_logQ`](@ref),
never recovered as `exp(Ω)`) until [`_use_dlogQ_tail`](@ref) says the
asymptotic [`_dlogQ_da_tail_series`](@ref) is the more accurate: the naive
quotient loses relative accuracy as `Q` falls, by about `eps(T) a / Q`, and
flips sign entirely by `Q ≈ 1e-16` in Float64, while the series' error
depends on `z - a` and not on the shape. A large shape therefore reaches the
series at a much larger `Q` than a small one, and `Q < √eps(T)` always does. The type-relative threshold
keeps a BigFloat caller on the exact quotient to the depth its precision
genuinely supports. At reduced precision (Float32) the two paths cross at
a higher error floor, so `dk` carries `~1e-5` relative error in the
transition band — a documented limit rather than a tunable. Every backend
receives finite, accurate gradients across the whole tail.

The `x <= 0` branch returns the same constant `(0, 0, 0, 0)`
[`_gamma_cdf_value_and_partials`](@ref) uses for its primal-only path, since
`log(Q(k, 0)) = log(1) = 0`.
"""
function _gamma_logccdf_value_and_partials(k::Real, θ::Real, x::Real)
    y = _normal_point(θ, x)
    if y !== x
        _, dk, dθ, dx = _gamma_logccdf_value_and_partials(k, θ, y)
        return (_gamma_logccdf(k, θ, x), dk, dθ, dx)
    end
    if _beyond_scale(θ, x)
        T = float(promote_type(typeof(k), typeof(θ), typeof(x)))
        z = zero(T)
        return (T(-Inf), z, z, z)
    end
    if x <= 0
        T = float(promote_type(typeof(k), typeof(θ), typeof(x)))
        z = zero(T)
        return (z, z, z, z)
    end
    z = x / θ
    Ω, Q = _gamma_logQ_pair(k, θ, x)
    # Where `Q` underflows, the log density and `Ω` are large and close, so the
    # hazard comes from the series that gave `Ω`.
    r = if _plain(Q) < floatmin(typeof(_plain(Q)))
        inv(θ * first(_upper_gamma_tail_series(promote(float(k), z)...)))
    else
        exp(logpdf(Gamma(k, θ), x) - Ω)
    end
    dx = -r
    dθ = (x / θ) * r
    if _use_dlogQ_tail(k, z, Q)
        dk = _dlogQ_da_tail_series(promote(k, z)...)
    else
        dk = -_grad_p_a_series(k, z) / Q
    end
    return (Ω, dk, dθ, dx)
end

@doc raw"""
Whether `∂ log Q / ∂a` should come from [`_dlogQ_da_tail_series`](@ref) rather
than the quotient `-∂P/∂a / Q`.

The quotient's relative error grows like `eps(T) a / Q`: the series for `∂P/∂a`
carries an absolute rounding error that `Q` does not dilute. The asymptotic
series truncates with relative error about `exp(-(z - a))`, whatever the shape.
The series is used once its error is the smaller, so a large shape reaches it
at a much larger `Q` than a small one: at `Q = 1e-3` the quotient is better at
shape `1` (`z - a = 5.9`) and the series is better from shape `1e3`
(`z - a ≈ 98`). Below `Q = √eps(T)` the quotient is never used, because it
loses its sign well before `Q` underflows.
"""
function _use_dlogQ_tail(a::Real, z::Real, Q::Real)
    ap = primal(a)
    zp = primal(z)
    Qp = primal(Q)
    ε = eps(typeof(Qp))
    Qp < sqrt(ε) && return true
    return zp - ap > log(Qp / (ε * max(ap, one(ap))))
end

@doc raw"""
Term budget for [`_dlogQ_da_tail_series`](@ref), sized to the series rather
than fixed.

The terms shrink by `(a - n) / z` per step, so with `δ = z - a` the product
falls below `eps` after about `√(2 a log(1 / eps) + δ²) - δ` terms, which grows
like `√a`. This budget is `√(72 a + δ²)` plus a margin of `100`, which covers
`log(1 / eps) ≤ 36`, with a floor of `2500` and a ceiling of `1_000_000`.
Non-finite inputs fall back to the floor.
"""
function _dlogQ_da_maxiters(a::Real, z::Real)
    ap = primal(a)
    zp = primal(z)
    n = sqrt(72 * ap + (zp - ap)^2) + 100
    isfinite(n) || return 2500
    return ceil(Int, clamp(n, 2500, 1_000_000))
end

# `S` and `∂S/∂a` in the asymptotic `Γ(a, z) = z^(a-1) e^(-z) S`.
function _upper_gamma_tail_series(
        a::T, z::T; maxiters::Int = _dlogQ_da_maxiters(a, z)
    ) where {T <: Real}
    t = one(T)
    s = zero(T)
    S = one(T)
    Sp = zero(T)
    prev = one(T)
    for n in 1:maxiters
        snew = (s * (a - n) + t) / z
        tnew = t * (a - n) / z
        mag = abs(tnew) + abs(snew)
        mag > prev && break
        S += tnew
        Sp += snew
        s, t = snew, tnew
        prev = mag
        mag < eps(T) * (abs(S) + abs(Sp)) && break
    end
    return S, Sp
end

@doc raw"""
`∂ log Q(a, z) / ∂a` deep in the right tail, from the large-`z` asymptotic
expansion of the unnormalised upper incomplete gamma,
`Γ(a, z) = z^{a-1} e^{-z} S` with `S = Σₙ ∏ⱼ₌₁ⁿ (a - j) / zⁿ`, giving

```math
\frac{∂ \log Q}{∂a} = \log z - ψ(a) + \frac{S'}{S}
```

`S` and its `a`-derivative `S'` are accumulated by the joint recurrence
`tₙ = tₙ₋₁ (a - n) / z`, `sₙ = (sₙ₋₁ (a - n) + tₙ₋₁) / z`, which never
divides by `(a - j)` and so is exact when `a` is an integer and the product
terminates. The expansion is asymptotic, not convergent: its terms shrink
until `n ≈ z - a` and then grow without bound, so the loop stops at that
optimal-truncation point, leaving an error of roughly the last included
term, `~e^{-(z-a)}`. Both exits watch the combined magnitude
`|tₙ| + |sₙ|`, not `tₙ` alone: at integer `a` the value series terminates
(`tₙ` hits an exact `0`) while the derivative series `sₙ` keeps
contributing, and stopping on `tₙ` there silently truncates `S'`. Used by
[`_gamma_logccdf_value_and_partials`](@ref) once
`Q < √eps(T)` (`~1.5e-8` in Float64): there `z - a ≳ 16` for any shape,
so the truncation error is at worst `~1e-7` and falls exponentially with
depth, while the exact `∂P/∂a / Q` quotient is *losing* a
digit for every decade `Q` drops (measured against finite differences of
the stock `logccdf`, both paths hold `~1e-6` relative error or better at
the crossover, the series reaching `~1e-12` once `Q < 1e-10`). The
iteration count to the `eps` exit grows like `√a` in the slow geometric
regime (`a` large, `z/a` near `1`), so the budget [`_dlogQ_da_maxiters`](@ref)
grows with the shape instead of capping the sum at a fixed `2500` terms.
"""
function _dlogQ_da_tail_series(
        a::T, z::T; maxiters::Int = _dlogQ_da_maxiters(a, z)
    ) where {T <: Real}
    S, Sp = _upper_gamma_tail_series(a, z; maxiters)
    return log(z) - digamma(a) + Sp / S
end

# The survival `1 - P(k, x/θ)`. `1 - F` is good to 1e-6 relative out to
# `x = θ (k + 4√k + 8)`, past which the log survival keeps the digits. It is one
# function with its own rule, as Mooncake pays for the choice when it traces it.
function _near_gamma(k::Real, θ::Real, x::Real)
    kp = _plain(k)
    return _plain(x) < _plain(θ) * (kp + 4 * sqrt(kp) + 8)
end

function _gamma_ccdf(k::Real, θ::Real, x::Real)
    _near_gamma(k, θ, x) && return 1 - _gamma_cdf(k, θ, x)
    return exp(_gamma_logccdf(k, θ, x))
end

function _gamma_ccdf_value_and_partials(k::Real, θ::Real, x::Real)
    if _near_gamma(k, θ, x)
        P, dk, dθ, dx = _gamma_cdf_value_and_partials(k, θ, x)
        return (1 - P, -dk, -dθ, -dx)
    end
    logQ, dk, dθ, dx = _gamma_logccdf_value_and_partials(k, θ, x)
    Q = exp(logQ)
    return (Q, Q * dk, Q * dθ, Q * dx)
end
