@doc """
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
"""
function truncated_ad_safe(
        dist::UnivariateDistribution, lower::Union{Real, Nothing},
        upper::Union{Real, Nothing}
    )
    if !isnothing(lower) && !isnothing(upper) &&
            !(primal(lower) <= primal(upper))
        throw(
            ArgumentError(
                "the lower bound must be less or equal than the upper bound"
            )
        )
    end
    return _truncate_by_hooks(dist, lower, upper)
end

function truncated_ad_safe(
        dist::UnivariateDistribution; lower::Union{Real, Nothing} = nothing,
        upper::Union{Real, Nothing} = nothing
    )
    return truncated_ad_safe(dist, lower, upper)
end

# The result type depends on whether each bound is given, never on its value, so
# the call infers. A bound at or beyond the support edge is stored but adds
# nothing to the mass: its CDF there is exactly `0` or `1`, which the helpers
# below return without evaluating a hook at the edge. The edge test uses the
# primal value, so an AD wrapper does not affect it.
_truncate_by_hooks(dist, ::Nothing, ::Nothing) = dist

function _truncate_by_hooks(dist, lower::Real, upper::Real)
    mass = _mass_fields(dist, lower, upper)
    return _truncated(dist, lower, upper, mass...)
end
function _truncate_by_hooks(dist, ::Nothing, upper::Real)
    mass = _mass_fields(dist, nothing, upper)
    return _truncated(dist, nothing, upper, mass...)
end
function _truncate_by_hooks(dist, lower::Real, ::Nothing)
    mass = _mass_fields(dist, lower, nothing)
    return _truncated(dist, lower, nothing, mass...)
end

# The mass fields of `Truncated` for the given bounds, in the order the
# constructor takes them: `loglcdf`, `lcdf`, `ucdf`, `tp` and `logtp`.
function _mass_fields(
        dist, lower::Union{Real, Nothing}, upper::Union{Real, Nothing}
    )
    T = float(
        promote_type(
            safe_partype(dist), _bound_type(lower),
            _bound_type(upper)
        )
    )
    loglcdf = _logcdf_lower(dist, lower, T)
    logucdf = _logcdf_upper(dist, upper, T)
    # Past the median the survival difference keeps precision the CDF
    # difference loses, so the mass is taken from the survival side.
    # With no lower bound the mass is the CDF at the upper one. The survival is
    # not asked for there, as the log of one that underflows gives `NaN`
    # gradients when a tape is replayed.
    logtp = if isnothing(lower)
        logucdf
    else
        _replayed(
            _log_mass, loglcdf, _logccdf_lower(dist, lower, T),
            _logccdf_upper(dist, upper, T), logucdf, loglcdf
        )
    end
    return loglcdf, exp(loglcdf), exp(logucdf), exp(logtp), logtp
end

# `Truncated` takes one element type for the bounds and the mass fields. Some
# AD number types, such as a ReverseDiff `TrackedReal`, differ in a type
# parameter between a parameter and a computed value, so `promote` joins them.
function _truncated(dist, lower::Real, upper::Real, rest...)
    return Truncated(dist, promote(lower, upper, rest...)...)
end
function _truncated(dist, ::Nothing, upper::Real, rest...)
    return Truncated(dist, nothing, promote(upper, rest...)...)
end
function _truncated(dist, lower::Real, ::Nothing, rest...)
    vals = promote(lower, rest...)
    return Truncated(dist, first(vals), nothing, Base.tail(vals)...)
end

_bound_type(::Nothing) = Union{}
_bound_type(::T) where {T <: Real} = T

# A bound that is a tape input can move on to or off the edge between replays,
# so it is always passed to the hooks.
function _below_edge(dist, lower::Real)
    return !_is_taped(lower) && primal(lower) <= _primal_end(minimum, dist)
end
function _above_edge(dist, upper::Real)
    return !_is_taped(upper) && primal(upper) >= _primal_end(maximum, dist) &&
        _proper(dist)
end

# `log P(X < lower)`, `log P(X ≤ upper)`, `log P(X ≥ lower)` and
# `log P(X > upper)`, each `0` or `-Inf` for an absent or edge bound.
_logcdf_lower(dist, ::Nothing, ::Type{T}) where {T} = _as_type(T, -Inf)
function _logcdf_lower(dist, lower::Real, ::Type{T}) where {T}
    _below_edge(dist, lower) && return _as_type(T, -Inf)
    return _as_type(T, _logcdf_below(dist, lower))
end

_logcdf_upper(dist, ::Nothing, ::Type{T}) where {T} = zero(T)
function _logcdf_upper(dist, upper::Real, ::Type{T}) where {T}
    _above_edge(dist, upper) && return zero(T)
    return _as_type(T, _call(logcdf_ad_safe, dist, upper))
end

_logccdf_lower(dist, ::Nothing, ::Type{T}) where {T} = zero(T)
function _logccdf_lower(dist, lower::Real, ::Type{T}) where {T}
    _below_edge(dist, lower) && return zero(T)
    return _as_type(T, _logccdf_from(dist, lower))
end

_logccdf_upper(dist, ::Nothing, ::Type{T}) where {T} = _as_type(T, -Inf)
function _logccdf_upper(dist, upper::Real, ::Type{T}) where {T}
    _above_edge(dist, upper) && return _as_type(T, -Inf)
    return _as_type(T, _call(logccdf_ad_safe, dist, upper))
end

# `log P(X < x)` and `log P(X ≥ x)`: the CDF and survival at `x`, shifted by the
# point mass at `x` for a discrete distribution.
_logcdf_below(dist, x) = _call(logcdf_ad_safe, dist, x)
function _logcdf_below(dist::DiscreteUnivariateDistribution, x)
    return _logsubexp(logcdf_ad_safe(dist, x), logpdf_ad_safe(dist, x))
end

_logccdf_from(dist, x) = _call(logccdf_ad_safe, dist, x)
function _logccdf_from(dist::DiscreteUnivariateDistribution, x)
    return _logaddexp(logccdf_ad_safe(dist, x), logpdf_ad_safe(dist, x))
end

# The CDF hooks of a `Truncated` are built from the log CDF and log survival of
# the untruncated distribution, as `Distributions`' own methods call a CDF that
# is not differentiable for every family, such as `Gamma`. The stored mass is
# not used with the lower bound past the median, where the stock constructor
# takes it from a CDF that rounds to 1.
#
# The survival is exactly 1 below the support and 0 from the upper bound. At the
# lower bound it is 1 for a continuous law, but a count has mass there.
_survival_is_one(d::Truncated{<:ContinuousUnivariateDistribution}, x) =
    !isnothing(d.lower) && x <= d.lower
_survival_is_one(d::Truncated, x) = !isnothing(d.lower) && x < d.lower

# `(log P(X ≤ x), log P(X > x))` for the truncated law.
function _truncated_logtails(d::Truncated, x::Real)
    dist, lower, upper = d.untruncated, d.lower, d.upper
    T = float(
        promote_type(
            safe_partype(dist), _bound_type(lower), _bound_type(upper),
            typeof(float(x))
        )
    )
    # Which side of the window `x` is on can change between replays of a
    # compiled tape, so these shortcuts are for values that are not on it. On
    # it, an empty interval has no mass, which gives the same tails.
    if !(_is_taped(x) || _is_taped(lower) || _is_taped(upper))
        _survival_is_one(d, x) && return _as_type(T, -Inf), zero(T)
        !isnothing(upper) && x >= upper &&
            return zero(T), _as_type(T, -Inf)
    end

    # `Truncated` stores the mass below the window and inside it, which are
    # accurate with the lower bound below the median. A compiled tape takes the
    # path below, where each choice is made again on replay.
    stored = primal(d.loglcdf) < -log(2) && isfinite(primal(d.logtp)) &&
        !(_is_taped(x) || _is_taped(d.logtp))
    if stored
        # Most points need one tail evaluation. The complement of the CDF
        # below keeps six digits or more until the CDF is within 1e-6 of 1.
        logF = _call(logcdf_ad_safe, dist, x)
        inside = isnothing(lower) ? logF : _logsubexp(logF, d.loglcdf)
        lo = _share(inside, d.logtp)
        primal(lo) < log1p(-oftype(float(primal(lo)), 1.0e-6)) &&
            return _as_type(T, lo), _as_type(T, log1p(-exp(lo)))
        loglcdf, logtp = d.loglcdf, d.logtp
    else
        loglcdf, _, _, _, logtp = _mass_fields(dist, lower, upper)
        logF = _call(logcdf_ad_safe, dist, x)
    end
    logS = _call(logccdf_ad_safe, dist, x)
    # Each mass is a difference of CDFs or of survivals, whichever side is
    # small there, so that neither has rounded to 1.
    below = _replayed(
        _log_interval, loglcdf, _logccdf_lower(dist, lower, T), logS,
        logF, loglcdf
    )
    above = _replayed(
        _log_interval, logF, logS, _logccdf_upper(dist, upper, T),
        _logcdf_upper(dist, upper, T), logF
    )
    lo = _replayed(_share, below, logtp)
    hi = _replayed(_share, above, logtp)
    return _replayed(_log_below, lo, hi), _replayed(_log_above, lo, hi)
end

# The log mass between two points, from their log survivals `s1`, `s2` where the
# log CDF `key` below them is past the median, else from their log CDFs `c2`,
# `c1`.
function _log_mass(key, s1, s2, c2, c1)
    primal(key) > -log(2) && return _logsubexp(s1, s2)
    return _logsubexp(c2, c1)
end

# `_log_mass` for an interval whose ends may be out of order, as they are for a
# point outside the truncation window.
function _log_interval(key, s1, s2, c2, c1)
    upper, lower = primal(key) > -log(2) ? (s1, s2) : (c2, c1)
    empty = primal(upper) <= primal(lower)
    empty && return oftype(float(s1 + s2 + c2 + c1), -Inf)
    return _log_mass(key, s1, s2, c2, c1)
end

# The log share `m - logtp` of the window. A share of nothing is a constant, as
# `-Inf - logtp` would keep a finite slope from `logtp`.
function _share(m, logtp)
    primal(m) == -Inf && return oftype(float(m - logtp), -Inf)
    return m - logtp
end

# The smaller tail is accurate, and the other is its complement.
_log_below(lo, hi) = primal(lo) < primal(hi) ? lo : log1p(-exp(hi))
_log_above(lo, hi) = primal(lo) < primal(hi) ? log1p(-exp(lo)) : hi

# Enzyme aborts when the tapes of an outside law's hooks are nested in the
# caller's, so such a law is called without inferring into it. The assertion
# keeps the result inferred.
function _call(f::F, dist, x) where {F}
    law = dist isa Truncated ? dist.untruncated : dist
    parentmodule(typeof(law)) === Distributions && return f(dist, x)
    R = Base.promote_op(f, typeof(dist), typeof(x))
    return Base.inferencebarrier(f)(dist, x)::R
end

function logcdf_ad_safe(d::Truncated, x::Real)
    return first(_call(_truncated_logtails, d, x))
end
function logccdf_ad_safe(d::Truncated, x::Real)
    return last(_call(_truncated_logtails, d, x))
end
# Whether `(F(x) - lcdf) / tp` from the stored mass is accurate at `x`: strictly
# inside a window that starts below the median and holds more than 1e-6. The
# bounds are compared by value, as a dual compares by its partials too. With
# the point or anything in the law on a compiled tape, the log route is taken,
# which chooses again on replay.
function _linear_mass(d::Truncated, x::Real)
    (_is_taped(x) || _is_taped(d.lcdf) || _is_taped(d.tp)) && return false
    (_is_taped(d.lower) || _is_taped(d.upper)) && return false
    _holds_tape(d.untruncated) && return false
    primal(d.lcdf) < 0.5 && primal(d.tp) > 1.0e-6 || return false
    !isnothing(d.lower) && primal(x) <= primal(d.lower) && return false
    return isnothing(d.upper) || primal(x) < primal(d.upper)
end

function _truncated_cdf(d::Truncated, x::Real)
    T = float(promote_type(typeof(d.lcdf), typeof(d.tp), typeof(x)))
    F = _call(cdf_ad_safe, d.untruncated, x)
    return _as_type(T, (F - d.lcdf) / d.tp)
end

function cdf_ad_safe(d::Truncated, x::Real)
    _linear_mass(d, x) && return _truncated_cdf(d, x)
    return _cdf_from_log(d, x)
end

# `1 - F` is good to 1e-6 relative down to a survival of 1e-6.
function ccdf_ad_safe(d::Truncated, x::Real)
    if _linear_mass(d, x)
        q = 1 - _truncated_cdf(d, x)
        primal(q) > 1.0e-6 && return q
    end
    return _ccdf_from_log(d, x)
end

# Out of line, as Enzyme otherwise pays for the log route when it is not taken.
@noinline _cdf_from_log(d, x) = exp(logcdf_ad_safe(d, x))
@noinline _ccdf_from_log(d, x) = exp(logccdf_ad_safe(d, x))

# The stock `logpdf` of a `Truncated` checks the window where a compiled tape
# records, so the side is chosen here instead.
function logpdf_ad_safe(d::Truncated, x::Real)
    lower = isnothing(d.lower) ? -Inf : d.lower
    upper = isnothing(d.upper) ? Inf : d.upper
    if !(_is_taped(x) || _is_taped(lower) || _is_taped(upper)) &&
            (x < lower || x > upper)
        return oftype(float(d.logtp + x), -Inf)
    end
    lp = _replayed(_share, logpdf_ad_safe(d.untruncated, x), d.logtp)
    return _replayed(_in_window, lp, x, lower, upper)
end

function _in_window(lp::Real, x::Real, lower::Real, upper::Real)
    (x < lower || x > upper) && return oftype(float(lp), -Inf)
    return float(lp)
end

pdf_ad_safe(d::Truncated, x::Real) =
    _replayed(_density_exp, logpdf_ad_safe(d, x))
