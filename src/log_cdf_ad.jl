# Log-space CDF and log-survival for `Gamma` and `Beta`, for the regime where
# the probability itself underflows. `log(gamma_inc(a, z)[1])` returns `-Inf`
# once `P(a, z)` falls below the smallest float, although `log P` is a finite
# number of order `a log z`, and every gradient is `NaN`. The functions here
# evaluate `log P` from a convergent series in log space, with analytic
# partials, and defer to the stock evaluators wherever those are accurate.

# Below this a stock probability is too close to underflow to trust `log`.
_underflow_floor(::Type{T}) where {T <: AbstractFloat} = sqrt(floatmin(T))

# Number of terms a positive series with leading term ratio `ρ` needs to reach
# machine precision. The ratio approaches one for large shapes, where the cap
# of a million terms bounds the time one call takes.
function _series_budget(ρ::Real)
    ρ < 1 || return 100_000
    return clamp(ceil(Int, 50 / -log(ρ)), 100_000, 1_000_000)
end

@doc """
The series `S(a, z) = Σ_{n ≥ 0} z^n / ((a + 1)_n)` in
`P(a, z) = z^a e^{-z} / Γ(a + 1) · S(a, z)`, and its derivative `∂S/∂a`.
Every term is positive, so the sum is exact to rounding. It converges fast for
`z` below `a`, which is the only regime where `P` is small enough to need it.
"""
function _gamma_p_series(a::T, z::T) where {T <: Real}
    ε = eps(typeof(primal(a)))
    t = one(T)
    S = one(T)
    h = zero(T)
    Sa = zero(T)
    for n in 1:_series_budget(primal(z) / (primal(a) + 1))
        d = a + n
        t *= z / d
        h += inv(d)
        S += t
        Sa -= t * h
        t <= ε * S && break
    end
    t <= ε * S || @warn "`_gamma_p_series` did not converge" maxlog = 1
    return S, Sa
end

@doc """
The series `S(α, β, x) = Σ_{n ≥ 0} t_n` in
`I_x(α, β) = x^α (1 - x)^β / (α B(α, β)) · S`, with
`t_n = Π_{j ≤ n} x (α + β + j - 1) / (α + j)`, and its derivatives in `α`
and `β`. Every term is positive.
"""
function _beta_p_series(α::T, β::T, x::T) where {T <: Real}
    ε = eps(typeof(primal(α)))
    t = one(T)
    S = one(T)
    hα = zero(T)
    hβ = zero(T)
    Sα = zero(T)
    Sβ = zero(T)
    for n in 1:_series_budget(primal(x))
        s = α + β + (n - 1)
        d = α + n
        t *= x * s / d
        hβ += inv(s)
        hα += inv(s) - inv(d)
        S += t
        Sα += t * hα
        Sβ += t * hβ
        t <= ε * S && break
    end
    t <= ε * S || @warn "`_beta_p_series` did not converge" maxlog = 1
    return S, Sα, Sβ
end

# `log P(a, z)` and the series values, for `P` below the underflow floor.
function _gamma_logP_series(a::T, z::T) where {T <: Real}
    S, Sa = _gamma_p_series(a, z)
    return a * log(z) - z - loggamma(a + 1) + log(S), S, Sa
end

# `log I_x(α, β)` and the series values, for `I` below the underflow floor.
function _beta_logI_series(α::T, β::T, x::T) where {T <: Real}
    S, Sα, Sβ = _beta_p_series(α, β, x)
    Ω = α * log(x) + β * log1p(-x) - log(α) - logbeta(α, β) + log(S)
    return Ω, S, Sα, Sβ
end

@doc """
AD-safe Gamma log CDF, `log(P(k, x/θ))`, the left-tail companion to
[`_gamma_logccdf`](@ref).

`SpecialFunctions.gamma_inc` underflows to `P = 0` for a small `x/θ` and a large
shape, so `log(P)` is `-Inf` while the true value is finite. Where `P` is below
the underflow floor this evaluates `log P` from the lower-gamma series in log
space; elsewhere it takes the log of `gamma_inc`'s own `P`. AD coverage follows
the pattern of [`_gamma_cdf`](@ref): [`_gamma_logcdf_value_and_partials`](@ref)
supplies the primal and the partials that every backend's rule consumes.
"""
function _gamma_logcdf(k::Real, θ::Real, x::Real)
    T = float(promote_type(typeof(k), typeof(θ), typeof(x)))
    x <= 0 && return T(-Inf)
    p = _gamma_cdf(k, θ, x)
    p > _underflow_floor(typeof(primal(p))) && return log(p)
    kp, zp, _ = promote(float(k), float(x / θ), zero(T))
    return first(_gamma_logP_series(kp, zp))
end

@doc """
Primal value and analytical partials `(Ω, dk, dθ, dx)` for
[`_gamma_logcdf`](@ref).

Where `P` is representable the partials are the relative derivatives of the
CDF: `dx` is `pdf / P` formed in log space, `dθ = -(x/θ) dx`, and `dk` divides
[`_grad_p_a_series`](@ref)'s `∂P/∂a` by `P`. Below the underflow floor `P` is
not representable, so the partials come from the log-space series instead:
`dx = k / (x S)`, `dθ = -k / (θ S)` and
`dk = log(z) - ψ(k + 1) + (∂S/∂k) / S` with `z = x/θ`.
"""
function _gamma_logcdf_value_and_partials(k::Real, θ::Real, x::Real)
    y = _normal_point(θ, x)
    if y !== x
        _, dk, dθ, dx = _gamma_logcdf_value_and_partials(k, θ, y)
        return (_gamma_logcdf(k, θ, x), dk, dθ, dx)
    end
    T = float(promote_type(typeof(k), typeof(θ), typeof(x)))
    z0 = zero(T)
    x <= 0 && return (T(-Inf), z0, z0, z0)
    _beyond_scale(θ, x) && return (z0, z0, z0, z0)
    z = x / θ
    p = _gamma_cdf(k, θ, x)
    if p > _underflow_floor(typeof(primal(p)))
        Ω = log(p)
        r = exp(logpdf(Gamma(k, θ), x) - Ω)
        return (Ω, _grad_p_a_series(k, z) / p, -z * r, r)
    end
    kp, zp, _ = promote(float(k), float(z), zero(T))
    Ω, S, Sa = _gamma_logP_series(kp, zp)
    dk = log(zp) - digamma(kp + 1) + Sa / S
    return (Ω, dk, -kp / (θ * S), kp / (x * S))
end

@doc """
AD-safe Beta log CDF, `log(I_x(α, β))`, for the case where `I` underflows.

`beta_inc` returns `0` for a small `x` and a large `α`, so `log` of it is `-Inf`
while the true value is finite. Where `I` is below the underflow floor this
evaluates `log I` from the incomplete-beta series in log space; elsewhere it
takes the log of `beta_inc`'s own value. The partials come from
[`_beta_logcdf_value_and_partials`](@ref).
"""
function _beta_logcdf(α::Real, β::Real, x::Real)
    T = float(promote_type(typeof(α), typeof(β), typeof(x)))
    x <= 0 && return T(-Inf)
    x >= 1 && return zero(T)
    p = _beta_cdf(α, β, x)
    p > _underflow_floor(typeof(primal(p))) && return log(p)
    ap, bp, xp, _ = promote(float(α), float(β), float(x), zero(T))
    return first(_beta_logI_series(ap, bp, xp))
end

@doc """
Primal value and analytical partials `(Ω, dα, dβ, dx)` for
[`_beta_logcdf`](@ref).

Where `I` is representable they are the relative derivatives
`(∂I/∂α, ∂I/∂β, f) / I` from [`_beta_cdf_value_and_partials`](@ref). Below the
underflow floor they come from the log-space series: `dx = α / (x (1 - x) S)`,
`dα = log x - 1/α - (ψ(α) - ψ(α + β)) + S_α / S` and
`dβ = log(1 - x) - (ψ(β) - ψ(α + β)) + S_β / S`.
"""
function _beta_logcdf_value_and_partials(α::Real, β::Real, x::Real)
    T = float(promote_type(typeof(α), typeof(β), typeof(x)))
    z0 = zero(T)
    x <= 0 && return (T(-Inf), z0, z0, z0)
    x >= 1 && return (z0, z0, z0, z0)
    p = _beta_cdf(α, β, x)
    if p > _underflow_floor(typeof(primal(p)))
        _, dα, dβ, dx = _beta_cdf_value_and_partials(α, β, x)
        return (log(p), dα / p, dβ / p, dx / p)
    end
    ap, bp, xp, _ = promote(float(α), float(β), float(x), zero(T))
    Ω, S, Sα, Sβ = _beta_logI_series(ap, bp, xp)
    ψ = digamma(ap + bp)
    return (
        Ω,
        log(xp) - inv(ap) - (digamma(ap) - ψ) + Sα / S,
        log1p(-xp) - (digamma(bp) - ψ) + Sβ / S,
        ap / (xp * (1 - xp) * S),
    )
end

@doc """
AD-safe Beta log survival, `log(1 - I_x(α, β))`.

Past the mean of the distribution the survival is the smaller probability, so it
is taken as `I_{1-x}(β, α)` through [`_beta_logcdf`](@ref), which stays finite
where that probability underflows; below the mean it is `log1p(-I_x(α, β))`,
which keeps full relative accuracy when the CDF is small. One function carries
both branches so a backend that builds its rule per call sees one call site.
"""
function _beta_logccdf(α::Real, β::Real, x::Real)
    T = float(promote_type(typeof(α), typeof(β), typeof(x)))
    x <= 0 && return zero(T)
    x >= 1 && return T(-Inf)
    if x > α / (α + β)
        return _beta_logcdf(β, α, 1 - x)
    end
    return log1p(-_beta_cdf(α, β, x))
end

@doc """
Primal value and analytical partials `(Ω, dα, dβ, dx)` for
[`_beta_logccdf`](@ref): past the mean the partials of `log I_{1-x}(β, α)`
mapped back to `(α, β, x)`, below it the partials of `log1p(-I_x(α, β))`,
`-(∂I/∂α, ∂I/∂β, f) / (1 - I)`.
"""
function _beta_logccdf_value_and_partials(α::Real, β::Real, x::Real)
    T = float(promote_type(typeof(α), typeof(β), typeof(x)))
    z0 = zero(T)
    x <= 0 && return (z0, z0, z0, z0)
    x >= 1 && return (T(-Inf), z0, z0, z0)
    if x > α / (α + β)
        Ω, dβ, dα, dy = _beta_logcdf_value_and_partials(β, α, 1 - x)
        return (Ω, dα, dβ, -dy)
    end
    I, dα, dβ, dx = _beta_cdf_value_and_partials(α, β, x)
    q = 1 - I
    return (log1p(-I), -dα / q, -dβ / q, -dx / q)
end
