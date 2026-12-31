# The AD-safe evaluation hooks. Each is an extension point: the generic method
# falls through to the stock Distributions function, and the `Gamma` methods
# route through the differentiable `_gamma_cdf` so a Gamma component stays
# differentiable in its shape/scale. A wrapper package adds methods for its own
# component types whose stock evaluation is not AD-safe.
#
# The generic method carries no type bound on `dist`. A leaf that implements
# the univariate interface by adding methods to the `Distributions` generic
# functions, without subtyping `UnivariateDistribution`, is evaluated the same
# way. The bound is dropped rather than replaced by a `hasmethod`/`applicable`
# gate: the fallback body is exactly the generic call, so a type that does not
# implement it already fails with a `MethodError` naming the missing method
# (`cdf(::Foo, ::Float64)`), which is the message a gate would have to
# reproduce.
#
# Upstream target: the whole family exists because `Distributions.cdf`/`logcdf`
# for `Gamma` route through `SpecialFunctions.gamma_inc` (and StatsFuns'
# `_gammalogcdf`/`_gammalogccdf`), which carry no shape derivative — the same
# gap `_gamma_cdf` fills. The hooks are deleted once a Gamma CDF
# differentiable in its parameters ships upstream and wrapper packages can call
# `cdf`/`logcdf` directly.
#
# The `TDist` methods (and those for `AffineDistribution` wrapping a t) are the
# same story one composition further out: a Student-t CDF is a regularised
# incomplete beta, so `Distributions.logcdf(::TDist)` reaches `beta_inc`
# through `StatsFuns.tdistlogcdf` and breaks the same way. They route through
# `_t_cdf` and its companions, which compose over `_beta_cdf`. `tdistlogcdf`
# is typed `(ν::T, x::T)`, so it promotes an untouched degrees of freedom to
# the AD type: the break lands even when only the location and scale are
# differentiated. Derived incomplete-Gamma (`Erlang`, `InverseGamma`, `Chi`,
# `Chisq`) and incomplete-Beta (`BetaPrime`, `FDist`) families compose over
# those same `Gamma` and `Beta` hooks.
#
# The `LogNormal`/`Weibull`/boundary methods guard support endpoints (`u <= 0`)
# where the underlying formula evaluates `log(max(u, 0))` or `0 * (-Inf)`
# (`log(max(u, 0))` for `LogNormal` in Distributions.jl `lognormal.jl`,
# `log1mexp(-zval)` with `zval = (max(u, 0)/θ)^α = 0` for `Weibull` in
# `weibull.jl`). Both produce `0 * (-Inf)` or `0/0` in the chain rule, so a
# finite primal comes back with a `NaN` gradient. `_on_support` returns the
# boundary value there, choosing again each time a compiled tape is replayed.

@inline function _boundary_type(dist, u::Real)
    return promote_type(safe_partype(dist), typeof(float(u)))
end

# `convert(T, x)` that is a compile-time no-op when `x` already has type `T`
# (the common case), so the identity conversion adds nothing to a differentiated
# trace on backends that record every call.
@inline _as_type(::Type{T}, x) where {T} = x isa T ? x : convert(T, x)

# Like `_as_type`, but only for a plain-float `T`. It keeps the return type of a
# `Float32`/`Float64` hook stable across its early returns, while an AD number
# type passes through untouched: converting between differently parametrised AD
# types records a real operation on the tape, which a hot survival hook should
# not pay for.
@inline _as_float(::Type{T}, x) where {T <: AbstractFloat} = _as_type(T, x)
@inline _as_float(::Type, x) = x

@inline function _as_gamma(d::Erlang)
    return Gamma(oftype(float(d.θ), d.α), d.θ; check_args = false)
end
@inline function _as_gamma(d::Chisq)
    return Gamma(d.ν / 2, oftype(float(d.ν), 2); check_args = false)
end

@inline _as_chisq(d::Chi) = Chisq(d.ν; check_args = false)

@inline _betaprime_z(u::Real) = u / (1 + u)
@inline _betaprime_1mz(u::Real) = inv(1 + u)
@inline _fdist_z(ν1, ν2, u::Real) = (ν1 * u) / (ν1 * u + ν2)
@inline _fdist_1mz(ν1, ν2, u::Real) = ν2 / (ν1 * u + ν2)

@inline _logaddexp(a::Real, b::Real) = _replayed(_logaddexp_values, a, b)

@inline function _logaddexp_values(a::Real, b::Real)
    T = float(promote_type(typeof(a), typeof(b)))
    ap, bp = primal(a), primal(b)
    (ap == -Inf && bp == -Inf) && return oftype(one(T), -Inf)
    # `Inf - Inf` is `NaN`, so an infinite term is the sum.
    ap == Inf && return oftype(one(T), Inf) + a
    bp == Inf && return oftype(one(T), Inf) + b
    return ap >= bp ? a + log1p(exp(b - a)) : b + log1p(exp(a - b))
end

@inline _logsubexp(a::Real, b::Real) = _replayed(_logsubexp_values, a, b)

@inline function _logsubexp_values(a::Real, b::Real)
    T = float(promote_type(typeof(a), typeof(b)))
    ap, bp = primal(a), primal(b)
    ap == -Inf && return oftype(one(T), -Inf)
    bp == -Inf && return _as_type(T, a)
    ap <= bp && return oftype(one(T), -Inf)
    return a + log1p(-exp(b - a))
end

function _mixture_logsumexp(fn::F, dist::UnivariateMixture, x::Real) where {F}
    ps = probs(dist)
    cs = components(dist)
    seed = zero(promote_type(float(eltype(ps)), typeof(float(x))))
    has_term = false
    max_t = seed
    for i in eachindex(ps, cs)
        pi = ps[i]
        iszero(pi) && continue
        t = log(pi) + fn(cs[i], x) + zero(seed)
        # On a tape the sum is taken term by term, so that an infinite or an
        # empty term is noticed again on each replay.
        if _is_taped(t)
            max_t = has_term ? _logaddexp(max_t, t) : t
        else
            max_t = has_term ? max(max_t, t) : t
        end
        has_term = true
    end
    has_term || return oftype(one(seed), -Inf)
    _is_taped(max_t) && return max_t
    _plain(max_t) == -Inf && return oftype(one(max_t), -Inf)
    _plain(max_t) == Inf && return max_t
    s = zero(max_t)
    for i in eachindex(ps, cs)
        pi = ps[i]
        iszero(pi) && continue
        t = log(pi) + fn(cs[i], x) + zero(seed)
        if _plain(t) != -Inf
            s += exp(t - max_t)
        end
    end
    return max_t + log(s)
end

@doc """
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
"""
logcdf_ad_safe(dist, u::Real) = _edged(_logcdf_at, dist, u)

function logcdf_ad_safe(dist::Gamma, u::Real)
    T = _boundary_type(dist, u)
    return _as_type(T, _gamma_logcdf(shape(dist), scale(dist), u))
end

function logcdf_ad_safe(dist::Beta, u::Real)
    T = _boundary_type(dist, u)
    return _as_type(T, _beta_logcdf(dist.α, dist.β, u))
end

function logcdf_ad_safe(dist::Erlang, u::Real)
    T = _boundary_type(dist, u)
    dist.α == 0 && return u < 0 ? oftype(one(T), -Inf) : zero(T)
    return logcdf_ad_safe(_as_gamma(dist), u)
end

function logcdf_ad_safe(dist::InverseGamma, u::Real)
    g = dist.invd
    return _on_support(-Inf, 0, u, shape(g), scale(g)) do v, k, θ
        logccdf_ad_safe(Gamma(k, θ; check_args = false), inv(v))
    end
end

logcdf_ad_safe(dist::Chisq, u::Real) = logcdf_ad_safe(_as_gamma(dist), u)

function logcdf_ad_safe(dist::Chi, u::Real)
    return _on_support(-Inf, 0, u, dist.ν) do v, ν
        logcdf_ad_safe(Chisq(ν; check_args = false), v^2)
    end
end

function logcdf_ad_safe(dist::BetaPrime, u::Real)
    return _on_support(-Inf, 0, u, dist.α, dist.β) do v, a, b
        d = Beta(a, b; check_args = false)
        logcdf_ad_safe(d, _betaprime_z(v))
    end
end

function logcdf_ad_safe(dist::FDist, u::Real)
    return _on_support(-Inf, 0, u, dist.ν1, dist.ν2) do v, a, b
        d = Beta(a / 2, b / 2; check_args = false)
        logcdf_ad_safe(d, _fdist_z(a, b, v))
    end
end

function logcdf_ad_safe(dist::TDist, u::Real)
    return _on_line(-Inf, 0, u, dist.ν) do v, ν
        _t_logcdf(ν, v)
    end
end

function logcdf_ad_safe(
        dist::Distributions.ContinuousAffineDistribution, u::Real
    )
    z = _standardise(dist, u)
    _positive_scale(dist.σ) && return logcdf_ad_safe(dist.ρ, z)
    return _log_at_least(dist.ρ, z)
end

# A scaled count reads how many counts lie below the point from plain values, so
# a compiled tape would keep the number it recorded. On a tape the whole call is
# one step, which reads it again on each replay. A law that
# `primal_distribution` cannot rebuild cannot be one step.
function _count_moves(dist::D, u::Real) where {D}
    return _holds_tape((dist, u)) &&
        Base.promote_op(primal_distribution, D) !== Union{}
end

# The sign of a scale picks the tail. A compiled tape keeps the choice, so a
# replay that changes the sign is an error.
@inline function _positive_scale(σ::Real)
    positive = _plain(σ) > 0
    _hold_sign(σ, positive)
    return positive
end

# The ReverseDiff extension adds the method that checks a number on a tape.
@inline _hold_sign(σ, positive) = nothing

function logcdf_ad_safe(dist::Distributions.DiscreteAffineDistribution, u::Real)
    _count_moves(dist, u) &&
        return forward_differentiated(logcdf_ad_safe, dist, u)
    T = float(_boundary_type(dist, u))
    zp = primal((u - dist.μ) / dist.σ)
    _plain(dist.σ) > 0 && return _as_type(T, logcdf_ad_safe(dist.ρ, zp))
    return convert(
        T, _logaddexp(logccdf_ad_safe(dist.ρ, zp), logpdf_ad_safe(dist.ρ, zp))
    )
end

function logcdf_ad_safe(dist::UnivariateMixture, u::Real)
    return _mixture_logsumexp(logcdf_ad_safe, dist, u)
end

# `Distributions` picks the tail of a `Normal` from its value, so the call is
# replayed as a whole on a compiled tape.
function _location_scale(f::F, dist::Normal, u::Real) where {F}
    call(μ, σ, v) = f(Normal(μ, σ; check_args = false), v)
    return _replayed(call, dist.μ, dist.σ, u)
end

logcdf_ad_safe(dist::Normal, u::Real) = _location_scale(_logcdf_at, dist, u)

function logcdf_ad_safe(dist::LogNormal, u::Real)
    return _on_support(-Inf, 0, u, dist.μ, dist.σ) do v, μ, σ
        logcdf(LogNormal(μ, σ; check_args = false), v)
    end
end

# Far above its scale a `Weibull` law has all its mass below the time, and
# `(x / θ)^α` overflows, as does its derivative. A time that far out is taken
# as one where the power is large but finite. `log(r) <= r - 1`, so nothing
# overflows while `α (r - 1) <= near`, the one test a usual call makes.
@inline function _weibull_point(θ::Real, α::Real, x::Real)
    s = _plain(θ)
    px = _plain(x)
    near = first(_power_limits(typeof(float(px - s))))
    # One type from both branches: a whole-number time would otherwise give
    # `Union{Int, Float64}`, which Enzyme cannot compile.
    _plain(α) * (px - s) <= near * s && return float(x)
    return _far_weibull_point(θ, α, float(x))
end

# The largest powers safe to leave alone, and to bring a far time back to.
@inline _power_limits(::Type) = (500, 600)
@inline _power_limits(::Type{Float32}) = (60, 75)

@noinline function _far_weibull_point(θ::Real, α::Real, x::Real)
    shape = primal(α)
    far = last(_power_limits(typeof(float(_plain(x) - _plain(θ)))))
    most = primal(θ) * exp((far - log(max(1, shape))) / shape)
    return most < _plain(x) < Inf ? oftype(x, most) : x
end

function logcdf_ad_safe(dist::Weibull, u::Real)
    return _on_support(-Inf, 0, u, dist.α, dist.θ) do v, α, θ
        w = _weibull_point(θ, α, v)
        z = (w / θ)^α
        # A power that underflows leaves `-Inf` with a `NaN` gradient, where
        # the log CDF is the log of the power.
        _plain(z) < floatmin(typeof(_plain(z))) && return α * log(w / θ)
        return log1mexp(-z)
    end
end

# `(x / α)^β` overflows far into one tail of a `LogLogistic` law, with a `NaN`
# gradient. The power taken on the side of the median that `x` is on is at
# most `1`. A parameter on a tape takes the logistic function of
# `β log(x / α)` instead, which is one step with no side to choose again on a
# replay. Enzyme differentiates inside `logistic`, where it gives `NaN`.
@inline function _loglogistic_power(α::Real, β::Real, x::Real)
    below = _plain(x) < _plain(α)
    return below, below ? (x / α)^β : (α / x)^β
end

@inline function _loglogistic_cdf(α::Real, β::Real, x::Real)
    _holds_tape((α, β)) && return logistic(β * log(x / α))
    below, s = _loglogistic_power(α, β, x)
    return (below ? s : one(s)) / (1 + s)
end

@inline function _loglogistic_ccdf(α::Real, β::Real, x::Real)
    _holds_tape((α, β)) && return logistic(-β * log(x / α))
    below, s = _loglogistic_power(α, β, x)
    return (below ? one(s) : s) / (1 + s)
end

@inline function _loglogistic_pdf(α::Real, β::Real, x::Real)
    if _holds_tape((α, β))
        z = β * log(x / α)
        return β / x * (logistic(z) * logistic(-z))
    end
    _, s = _loglogistic_power(α, β, x)
    return β / x * (s / (1 + s)^2)
end

# `f(α, β, v)` inside the support. A point on a tape is read again on each
# replay. A plain one is settled here, as the replayed call costs a compiled
# tape several times as much.
@inline function _loglogistic_on_support(
        f::F, dist::LogLogistic, u::Real, below, above
    ) where {F}
    α, β = dist.α, dist.β
    _holds_tape(u) &&
        return _on_support((v, a, b) -> f(a, b, v), below, above, u, α, β)
    v = _plain(u)
    v <= 0 || v == Inf || return f(α, β, u)
    T = float(_boundary_type(dist, u))
    return convert(T, v <= 0 ? below : above)
end

function cdf_ad_safe(dist::LogLogistic, u::Real)
    return _loglogistic_on_support(_loglogistic_cdf, dist, u, 0, 1)
end

function ccdf_ad_safe(dist::LogLogistic, u::Real)
    return _loglogistic_on_support(_loglogistic_ccdf, dist, u, 1, 0)
end

function pdf_ad_safe(dist::LogLogistic, t::Real)
    return _loglogistic_on_support(_loglogistic_pdf, dist, t, 0, 0)
end

function logcdf_ad_safe(dist::Skellam, u::Real)
    k, edge = _skellam_step(dist, u)
    isnothing(k) && return log(edge)
    k < 0 && return log(_skellam_cdf(dist.μ1, dist.μ2, k))
    return log1p(-_skellam_cdf(dist.μ2, dist.μ1, -k - 1))
end

@doc """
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
"""
cdf_ad_safe(dist, u::Real) = _edged(_cdf_at, dist, u)

function cdf_ad_safe(dist::Gamma, u::Real)
    T = _boundary_type(dist, u)
    return _as_type(T, _gamma_cdf(shape(dist), scale(dist), u))
end

function cdf_ad_safe(dist::Beta, u::Real)
    T = _boundary_type(dist, u)
    return _as_type(T, _beta_cdf(dist.α, dist.β, u))
end

function cdf_ad_safe(dist::Erlang, u::Real)
    T = _boundary_type(dist, u)
    dist.α == 0 && return u < 0 ? zero(T) : one(T)
    return cdf_ad_safe(_as_gamma(dist), u)
end

function cdf_ad_safe(dist::InverseGamma, u::Real)
    g = dist.invd
    return _on_support(0, 1, u, shape(g), scale(g)) do v, k, θ
        ccdf_ad_safe(Gamma(k, θ; check_args = false), inv(v))
    end
end

cdf_ad_safe(dist::Chisq, u::Real) = cdf_ad_safe(_as_gamma(dist), u)

function cdf_ad_safe(dist::Chi, u::Real)
    return _on_support(0, 1, u, dist.ν) do v, ν
        cdf_ad_safe(Chisq(ν; check_args = false), v^2)
    end
end

function cdf_ad_safe(dist::BetaPrime, u::Real)
    return _on_support(0, 1, u, dist.α, dist.β) do v, a, b
        d = Beta(a, b; check_args = false)
        cdf_ad_safe(d, _betaprime_z(v))
    end
end

function cdf_ad_safe(dist::FDist, u::Real)
    return _on_support(0, 1, u, dist.ν1, dist.ν2) do v, a, b
        d = Beta(a / 2, b / 2; check_args = false)
        cdf_ad_safe(d, _fdist_z(a, b, v))
    end
end

function cdf_ad_safe(dist::TDist, u::Real)
    return _on_line(0, 1, u, dist.ν) do v, ν
        _t_cdf(ν, v)
    end
end

function cdf_ad_safe(dist::Distributions.ContinuousAffineDistribution, u::Real)
    z = _standardise(dist, u)
    _positive_scale(dist.σ) && return cdf_ad_safe(dist.ρ, z)
    return _at_least(dist.ρ, z)
end

function cdf_ad_safe(dist::Distributions.DiscreteAffineDistribution, u::Real)
    _count_moves(dist, u) &&
        return forward_differentiated(cdf_ad_safe, dist, u)
    T = float(_boundary_type(dist, u))
    zp = primal((u - dist.μ) / dist.σ)
    _plain(dist.σ) > 0 && return _as_type(T, cdf_ad_safe(dist.ρ, zp))
    return _as_type(T, ccdf_ad_safe(dist.ρ, zp) + pdf_ad_safe(dist.ρ, zp))
end

function _mixture_sum(fn::F, dist::UnivariateMixture, x::Real) where {F}
    ps = probs(dist)
    cs = components(dist)
    acc = zero(promote_type(float(eltype(ps)), typeof(float(x))))
    has_term = false
    for i in eachindex(ps, cs)
        pi = ps[i]
        iszero(pi) && continue
        term = pi * fn(cs[i], x)
        acc = has_term ? acc + term : term + zero(acc)
        has_term = true
    end
    return acc
end

function cdf_ad_safe(dist::UnivariateMixture, u::Real)
    return _mixture_sum(cdf_ad_safe, dist, u)
end

cdf_ad_safe(dist::Normal, u::Real) = _location_scale(_cdf_at, dist, u)

function cdf_ad_safe(dist::LogNormal, u::Real)
    return _on_support(0, 1, u, dist.μ, dist.σ) do v, μ, σ
        cdf(LogNormal(μ, σ; check_args = false), v)
    end
end

function cdf_ad_safe(dist::Weibull, u::Real)
    return _on_support(0, 1, u, dist.α, dist.θ) do v, α, θ
        cdf(Weibull(α, θ; check_args = false), _weibull_point(θ, α, v))
    end
end

function cdf_ad_safe(dist::Skellam, u::Real)
    k, edge = _skellam_step(dist, u)
    isnothing(k) && return edge
    return _skellam_cdf(dist.μ1, dist.μ2, k)
end

@doc raw"""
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
"""
logccdf_ad_safe(dist, u::Real) = _edged(_logccdf_at, dist, u)

function logccdf_ad_safe(dist::Gamma, u::Real)
    T = _boundary_type(dist, u)
    return _as_type(T, _gamma_logccdf(shape(dist), scale(dist), u))
end

function logccdf_ad_safe(dist::Beta, u::Real)
    T = _boundary_type(dist, u)
    # One rule call; `_beta_logccdf` picks the tail.
    return _as_float(T, _beta_logccdf(dist.α, dist.β, u))
end

function logccdf_ad_safe(dist::Erlang, u::Real)
    T = _boundary_type(dist, u)
    dist.α == 0 && return u < 0 ? zero(T) : oftype(one(T), -Inf)
    return logccdf_ad_safe(_as_gamma(dist), u)
end

function logccdf_ad_safe(dist::InverseGamma, u::Real)
    g = dist.invd
    return _on_support(0, -Inf, u, shape(g), scale(g)) do v, k, θ
        logcdf_ad_safe(Gamma(k, θ; check_args = false), inv(v))
    end
end

logccdf_ad_safe(dist::Chisq, u::Real) = logccdf_ad_safe(_as_gamma(dist), u)

function logccdf_ad_safe(dist::Chi, u::Real)
    return _on_support(0, -Inf, u, dist.ν) do v, ν
        logccdf_ad_safe(Chisq(ν; check_args = false), v^2)
    end
end

function logccdf_ad_safe(dist::BetaPrime, u::Real)
    return _on_support(0, -Inf, u, dist.α, dist.β) do v, a, b
        d = Beta(b, a; check_args = false)
        logcdf_ad_safe(d, _betaprime_1mz(v))
    end
end

function logccdf_ad_safe(dist::FDist, u::Real)
    return _on_support(0, -Inf, u, dist.ν1, dist.ν2) do v, a, b
        d = Beta(b / 2, a / 2; check_args = false)
        logcdf_ad_safe(d, _fdist_1mz(a, b, v))
    end
end

function logccdf_ad_safe(dist::TDist, u::Real)
    return _on_line(0, -Inf, u, dist.ν) do v, ν
        _t_logccdf(ν, v)
    end
end

function logccdf_ad_safe(
        dist::Distributions.ContinuousAffineDistribution, u::Real
    )
    z = _standardise(dist, u)
    _positive_scale(dist.σ) && return logccdf_ad_safe(dist.ρ, z)
    return _log_less_than(dist.ρ, z)
end

function logccdf_ad_safe(
        dist::Distributions.DiscreteAffineDistribution, u::Real
    )
    _count_moves(dist, u) &&
        return forward_differentiated(logccdf_ad_safe, dist, u)
    T = float(_boundary_type(dist, u))
    zp = primal((u - dist.μ) / dist.σ)
    _plain(dist.σ) > 0 && return _as_type(T, logccdf_ad_safe(dist.ρ, zp))
    return convert(
        T, _logsubexp(logcdf_ad_safe(dist.ρ, zp), logpdf_ad_safe(dist.ρ, zp))
    )
end

function logccdf_ad_safe(dist::UnivariateMixture, u::Real)
    return _mixture_logsumexp(logccdf_ad_safe, dist, u)
end

logccdf_ad_safe(dist::Normal, u::Real) = _location_scale(_logccdf_at, dist, u)

function logccdf_ad_safe(dist::LogNormal, u::Real)
    return _on_support(0, -Inf, u, dist.μ, dist.σ) do v, μ, σ
        logccdf(LogNormal(μ, σ; check_args = false), v)
    end
end

function logccdf_ad_safe(dist::Weibull, u::Real)
    return _on_support(0, -Inf, u, dist.α, dist.θ) do v, α, θ
        logccdf(Weibull(α, θ; check_args = false), _weibull_point(θ, α, v))
    end
end

function logccdf_ad_safe(dist::Skellam, u::Real)
    k, edge = _skellam_step(dist, u)
    isnothing(k) && return log(1 - edge)
    k < 0 && return log1p(-_skellam_cdf(dist.μ1, dist.μ2, k))
    return log(_skellam_cdf(dist.μ2, dist.μ1, -k - 1))
end

@doc raw"""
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
"""
ccdf_ad_safe(dist, u::Real) = _edged(_ccdf_at, dist, u)

@inline function ccdf_ad_safe(dist::Gamma, u::Real)
    T = _boundary_type(dist, u)
    # An infinite point is chosen like a support edge, so a replay sees it.
    return _as_type(
        T, _on_support(_gamma_survival, 1, 0, u, shape(dist), scale(dist))
    )
end

_gamma_survival(v, k, θ) = _gamma_ccdf(k, θ, v)

function ccdf_ad_safe(dist::Beta, u::Real)
    T = _boundary_type(dist, u)
    return _as_float(T, exp(_beta_logccdf(dist.α, dist.β, u)))
end

function ccdf_ad_safe(dist::Erlang, u::Real)
    T = _boundary_type(dist, u)
    dist.α == 0 && return u < 0 ? one(T) : zero(T)
    return ccdf_ad_safe(_as_gamma(dist), u)
end

function ccdf_ad_safe(dist::InverseGamma, u::Real)
    g = dist.invd
    return _on_support(1, 0, u, shape(g), scale(g)) do v, k, θ
        cdf_ad_safe(Gamma(k, θ; check_args = false), inv(v))
    end
end

ccdf_ad_safe(dist::Chisq, u::Real) = ccdf_ad_safe(_as_gamma(dist), u)

function ccdf_ad_safe(dist::Chi, u::Real)
    return _on_support(1, 0, u, dist.ν) do v, ν
        ccdf_ad_safe(Chisq(ν; check_args = false), v^2)
    end
end

function ccdf_ad_safe(dist::BetaPrime, u::Real)
    return _on_support(1, 0, u, dist.α, dist.β) do v, a, b
        d = Beta(b, a; check_args = false)
        cdf_ad_safe(d, _betaprime_1mz(v))
    end
end

function ccdf_ad_safe(dist::FDist, u::Real)
    return _on_support(1, 0, u, dist.ν1, dist.ν2) do v, a, b
        d = Beta(b / 2, a / 2; check_args = false)
        cdf_ad_safe(d, _fdist_1mz(a, b, v))
    end
end

function ccdf_ad_safe(dist::TDist, u::Real)
    return _on_line(1, 0, u, dist.ν) do v, ν
        _t_ccdf(ν, v)
    end
end

function ccdf_ad_safe(dist::Distributions.ContinuousAffineDistribution, u::Real)
    z = _standardise(dist, u)
    _positive_scale(dist.σ) && return ccdf_ad_safe(dist.ρ, z)
    return _less_than(dist.ρ, z)
end

function ccdf_ad_safe(dist::Distributions.DiscreteAffineDistribution, u::Real)
    _count_moves(dist, u) &&
        return forward_differentiated(ccdf_ad_safe, dist, u)
    T = float(_boundary_type(dist, u))
    zp = primal((u - dist.μ) / dist.σ)
    _plain(dist.σ) > 0 && return _as_type(T, ccdf_ad_safe(dist.ρ, zp))
    return _as_type(T, cdf_ad_safe(dist.ρ, zp) - pdf_ad_safe(dist.ρ, zp))
end

function ccdf_ad_safe(dist::UnivariateMixture, u::Real)
    return _mixture_sum(ccdf_ad_safe, dist, u)
end

ccdf_ad_safe(dist::Normal, u::Real) = _location_scale(_ccdf_at, dist, u)

function ccdf_ad_safe(dist::LogNormal, u::Real)
    return _on_support(1, 0, u, dist.μ, dist.σ) do v, μ, σ
        ccdf(LogNormal(μ, σ; check_args = false), v)
    end
end

function ccdf_ad_safe(dist::Weibull, u::Real)
    return _on_support(1, 0, u, dist.α, dist.θ) do v, α, θ
        ccdf(Weibull(α, θ; check_args = false), _weibull_point(θ, α, v))
    end
end

function ccdf_ad_safe(dist::Skellam, u::Real)
    k, edge = _skellam_step(dist, u)
    isnothing(k) && return 1 - edge
    k < 0 && return 1 - _skellam_cdf(dist.μ1, dist.μ2, k)
    return _skellam_cdf(dist.μ2, dist.μ1, -k - 1)
end

# The `Exponential` hooks are written out, as the general ones are several times
# slower to differentiate.
function cdf_ad_safe(dist::Exponential, u::Real)
    return _on_support(0, 1, u, scale(dist)) do v, θ
        cdf(Exponential(θ; check_args = false), v)
    end
end

function ccdf_ad_safe(dist::Exponential, u::Real)
    return _on_support(1, 0, u, scale(dist)) do v, θ
        ccdf(Exponential(θ; check_args = false), v)
    end
end

function logcdf_ad_safe(dist::Exponential, u::Real)
    return _on_support(-Inf, 0, u, scale(dist)) do v, θ
        logcdf(Exponential(θ; check_args = false), v)
    end
end

function logccdf_ad_safe(dist::Exponential, u::Real)
    return _on_support(0, -Inf, u, scale(dist)) do v, θ
        logccdf(Exponential(θ; check_args = false), v)
    end
end

# The density is finite at zero, so only a negative or infinite point is off it.
function logpdf_ad_safe(dist::Exponential, t::Real)
    return _replayed(t, scale(dist)) do v, θ
        _plain(v) < 0 || _plain(v) == Inf ||
            return logpdf(Exponential(θ; check_args = false), v)
        return oftype(float(v + θ), -Inf)
    end
end

@doc """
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
"""
@inline pdf_ad_safe(dist, t::Real) = _edged(_pdf_at, dist, t)

function pdf_ad_safe(dist::Exponential, t::Real)
    return _replayed(t, scale(dist)) do v, θ
        _plain(v) < 0 || _plain(v) == Inf ||
            return pdf(Exponential(θ; check_args = false), v)
        return zero(float(v + θ))
    end
end

# From the log density, which gives the limits at the edges of the support.
function pdf_ad_safe(dist::Beta, t::Real)
    return _replayed(_density_exp, logpdf_ad_safe(dist, t))
end

# Positive-support families whose parameters are all real numbers.
const _REAL_PARAMETER_FAMILIES = Union{
    Gamma, InverseGamma, Chi, Chisq, BetaPrime, FDist, LogNormal, Weibull,
}
const _POSITIVE_SUPPORT_FAMILIES = Union{_REAL_PARAMETER_FAMILIES, Erlang}

# A constructor and the parameters it takes, so a density can be rebuilt inside
# a replayed call. The `Erlang` shape is an integer, so it is not an argument.
_rebuild(d::Erlang) = (θ -> Erlang(d.α, θ; check_args = false), (d.θ,))
function _rebuild(d::_REAL_PARAMETER_FAMILIES)
    return (_constructor(d), params(d))
end
_constructor(::Gamma) = (a...) -> Gamma(a...; check_args = false)
_constructor(::InverseGamma) = (a...) -> InverseGamma(a...; check_args = false)
_constructor(::Chi) = (a...) -> Chi(a...; check_args = false)
_constructor(::Chisq) = (a...) -> Chisq(a...; check_args = false)
_constructor(::BetaPrime) = (a...) -> BetaPrime(a...; check_args = false)
_constructor(::FDist) = (a...) -> FDist(a...; check_args = false)
_constructor(::LogNormal) = (a...) -> LogNormal(a...; check_args = false)
_constructor(::Weibull) = (a...) -> Weibull(a...; check_args = false)

# A scale that has underflowed leaves no density at a positive point.
_no_density(d, v) = false
_no_density(d::Union{Gamma, Erlang}, v) = _beyond_scale(d.θ, v)

# The log density of a positive-support family, with its limit at zero. The
# side of zero is chosen again each time a compiled tape is replayed.
@inline function _log_density(dist, t::Real)
    T = _boundary_type(dist, t)
    # Only a compiled tape needs the law rebuilt, to choose the side again on
    # each replay.
    _holds_tape((dist, t)) || return _as_float(T, _positive_logpdf(dist, t))
    build, ps = _rebuild(dist)
    function call(v, p::Vararg{Real, M}) where {M}
        return _positive_logpdf(build(p...), v)
    end
    return _as_float(T, _replayed(call, t, ps...))
end

@inline function _positive_logpdf(d, v::Real)
    _has_density(d, v) && return logpdf(d, _density_point(d, v))
    return _edge_density(d, v)
end

# Out of line, as Mooncake otherwise pays for this branch on every call.
@noinline function _edge_density(d, v::Real)
    S = float(_boundary_type(d, v))
    # A `NaN` point stays visible, in the value and the gradient.
    isnan(_plain(v)) && return convert(S, logpdf(d, v))::S
    _plain(v) == 0 && return convert(S, _logpdf_at_zero(d, v))::S
    return convert(S, -Inf)::S
end

_density_point(d, v) = v
_density_point(d::Weibull, v) = _weibull_point(d.θ, d.α, v)

# Inside the support of a positive family, where its log density is its own.
function _has_density(d, v::Real)
    return _plain(v) > 0 && _plain(v) < Inf && !_no_density(d, v)
end

# A density that behaves as `x^s` at its edge is `0` there for `s > 0` and
# infinite for `s < 0`. `limit` is the log density for `s == 0`, written so
# that its derivative in the point is the one-sided one.
function _edge_logpdf(s::Real, limit::Real)
    _plain(s) > 0 && return oftype(float(limit), -Inf)
    _plain(s) < 0 && return oftype(float(limit), Inf)
    return float(limit)
end

_logpdf_at_zero(d::Gamma, t) = _edge_logpdf(d.α - 1, -log(d.θ) - t / d.θ)
_logpdf_at_zero(d::Erlang, t) = _edge_logpdf(d.α - 1, -log(d.θ) - t / d.θ)
_logpdf_at_zero(d::Weibull, t) = _edge_logpdf(d.α - 1, -log(d.θ) - t / d.θ)
function _logpdf_at_zero(d::Chisq, t)
    return _edge_logpdf(d.ν / 2 - 1, -log(oftype(float(d.ν), 2)) - t / 2)
end
function _logpdf_at_zero(d::Chi, t)
    return _edge_logpdf(d.ν - 1, log(2 / oftype(float(d.ν), π)) / 2 - t^2 / 2)
end
function _logpdf_at_zero(d::BetaPrime, t)
    return _edge_logpdf(d.α - 1, log(d.β) - (1 + d.β) * t)
end
function _logpdf_at_zero(d::FDist, t)
    return _edge_logpdf(d.ν1 / 2 - 1, -(d.ν2 + 2) / d.ν2 * t)
end
# Both densities vanish at zero.
function _logpdf_at_zero(d::Union{InverseGamma, LogNormal}, t)
    return oftype(float(sum(params(d)) + t), -Inf)
end

# `exp` of a log density, with no derivative where it is infinite, so that
# `Inf` times a zero derivative does not give `NaN`.
function _density_exp(lp::Real)
    _plain(lp) == Inf && return oftype(float(lp), Inf)
    return exp(lp)
end

# Positive-support families evaluate `log(t)` at `t <= 0` (throwing
# `DomainError` on `InverseGamma` or yielding `0 * (-Inf) = NaN` partials at
# `t == 0`); stock `pdf(::LogNormal)` takes `log(zero(x))` at the boundary,
# so the `-Inf` carries through the chain rule as `0 * (-Inf)` and the
# gradient comes back `NaN`, so the boundary value is returned there instead.
@inline function pdf_ad_safe(dist::_POSITIVE_SUPPORT_FAMILIES, t::Real)
    _holds_tape((dist, t)) &&
        return _replayed(_density_exp, _log_density(dist, t))
    T = _boundary_type(dist, t)
    _has_density(dist, t) &&
        return _as_float(T, exp(logpdf(dist, _density_point(dist, t))))
    return _as_float(T, _density_exp(_edge_density(dist, t)))
end

function pdf_ad_safe(dist::Distributions.ContinuousAffineDistribution, t::Real)
    z = _standardise(dist, t)
    return pdf_ad_safe(dist.ρ, z) / abs(dist.σ)
end

function pdf_ad_safe(dist::UnivariateMixture, t::Real)
    return _mixture_sum(pdf_ad_safe, dist, t)
end

function _skellam_pmf(
        fn::F, dist::Skellam, t::Real, off_support::Float64
    ) where {F}
    T = float(_boundary_type(dist, t))
    tp = primal(t)
    isnan(tp) && return oftype(one(T), NaN)
    if isinteger(tp) && abs(tp) <= Float64(typemax(Int) ÷ 2)
        return _as_type(T, fn(dist, round(Int, tp)))
    end
    return oftype(one(T), off_support)
end

function pdf_ad_safe(dist::Skellam, t::Real)
    return _skellam_pmf(pdf, dist, t, 0.0)
end

@doc """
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
"""
@inline logpdf_ad_safe(dist, t::Real) = _edged(_logpdf_at, dist, t)

function logpdf_ad_safe(dist::Beta, t::Real)
    T = _boundary_type(dist, t)
    out = _replayed(t, dist.α, dist.β) do v, α, β
        # `B(1, β) = 1 / β` and `B(α, 1) = 1 / α` give the edge values.
        _plain(v) == 0 && return _edge_logpdf(α - 1, log(β) - (β - 1) * v)
        _plain(v) == 1 && return _edge_logpdf(β - 1, log(α) + (α - 1) * (v - 1))
        (_plain(v) < 0 || _plain(v) > 1) &&
            return oftype(float(v + α + β), -Inf)
        (α - 1) * log(v) + (β - 1) * log1p(-v) - logbeta(α, β)
    end
    return _as_float(T, out)
end

@inline function logpdf_ad_safe(dist::_POSITIVE_SUPPORT_FAMILIES, t::Real)
    return _log_density(dist, t)
end

function logpdf_ad_safe(
        dist::Distributions.ContinuousAffineDistribution, t::Real
    )
    z = _standardise(dist, t)
    lp = logpdf_ad_safe(dist.ρ, z)
    # The Jacobian term has a derivative, and a density of zero has none.
    _plain(lp) == -Inf && return oftype(float(lp - dist.σ), -Inf)
    return lp - log(abs(dist.σ))
end

function logpdf_ad_safe(dist::UnivariateMixture, t::Real)
    return _mixture_logsumexp(logpdf_ad_safe, dist, t)
end

function logpdf_ad_safe(dist::Skellam, t::Real)
    return _skellam_pmf(logpdf, dist, t, -Inf)
end

const _IFT_QUANTILE_FAMILIES = Union{
    Gamma, Beta, Erlang, InverseGamma, Chi, Chisq, BetaPrime, FDist, TDist,
    UnivariateMixture{Continuous},
}

# Two-step Newton implicit-function envelope from the frozen primal quantile.
# Iteration 1 uses the exact primal root `x0` so `x1` has `O(Δθ^2)` error
# (exact first derivatives on all backends); iteration 2 squares the error to
# `O(Δθ^4)`, giving exact second-order `ForwardDiff.hessian` derivatives in
# both bulk and deep log-space tails.
# The quantile of the primal distribution, held out of differentiation, as a
# value of type `T`. The inference barrier avoids an Enzyme bug. When the call
# is inferred, Enzyme compiles the root finding inside `quantile`, and under
# `--code-coverage` its LLVM verifier fails on an inlined `nextfloat` whatever
# rule marks the call. The conversion restores the concrete type. Remove the
# barrier once Enzyme is fixed. The derivative comes from the Newton steps in
# `_quantile_ad_safe_ift`, not from differentiating this solve.
function _primal_quantile(dist, p::Real, ::Type{T}) where {T}
    p0 = primal(p)
    solve = nondifferentiable(() -> quantile(primal_distribution(dist), p0))
    return convert(T, Base.inferencebarrier(solve)())::T
end

function _quantile_ad_safe_ift(dist, p::Real)
    p0 = primal(p)
    (0 <= p0 <= 1) ||
        throw(DomainError(p, "quantile probability `p` must lie in [0, 1]"))
    T = promote_type(float(safe_partype(dist)), typeof(float(p)))
    p0 == 0 && return _as_type(T, minimum(dist))
    p0 == 1 && return _as_type(T, maximum(dist))
    if dist isa Erlang && dist.α == 0
        return zero(T)
    end
    x = _primal_quantile(dist, p, T)
    x0 = primal(x)
    # When the plain quantile rounds to the edge of the support, the density
    # and CDF steps below divide by zero (or log a zero density) and return
    # `NaN` for both value and gradient. The quantile is then the support
    # bound itself, which carries no gradient, so return it as is.
    lo = primal(minimum(dist))
    hi = primal(maximum(dist))
    (lo < x0 < hi) || return x
    # A Newton step that leaves the open support, or is not finite, means the
    # primal quantile was too far from the root for the step to be useful
    # (the stock `Beta` quantile is not a root below `p ≈ 1e-78`). Keep the
    # previous iterate, i.e. the plain quantile, instead of propagating `NaN`.
    inside(xn) = lo < _plain(xn) < hi
    if p0 < 1.0e-6
        lp = log(p)
        for _ in 1:2
            lc = logcdf_ad_safe(dist, x)
            xn = x - (lc - lp) * exp(lc - logpdf_ad_safe(dist, x))
            x = inside(xn) ? xn : x
        end
    elseif p0 > 1 - 1.0e-6
        lq = log1p(-p)
        for _ in 1:2
            lcc = logccdf_ad_safe(dist, x)
            xn = x + (lcc - lq) * exp(lcc - logpdf_ad_safe(dist, x))
            x = inside(xn) ? xn : x
        end
    else
        for _ in 1:2
            xn = x + (p - cdf_ad_safe(dist, x)) / pdf_ad_safe(dist, x)
            x = inside(xn) ? xn : x
        end
    end
    return x
end

@doc """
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
"""
quantile_ad_safe(dist, p::Real) = quantile(dist, p)

# Through `forward_differentiated`, so that a reverse backend meets one rule
# here and does not compile the Newton steps.
function quantile_ad_safe(dist::_IFT_QUANTILE_FAMILIES, p::Real)
    return forward_differentiated(_quantile_ad_safe_ift, dist, p)
end

function quantile_ad_safe(
        dist::Distributions.ContinuousAffineDistribution, p::Real
    )
    q = _plain(dist.σ) > 0 ? p : 1 - p
    return dist.μ + dist.σ * quantile_ad_safe(dist.ρ, q)
end
