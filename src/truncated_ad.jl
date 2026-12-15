@doc """
AD-safe `truncated(dist, lower, upper)`.

The `Distributions` constructor stores the boundary CDFs of the truncation
eagerly, so a bound at the edge of the support evaluates the CDF there. Under an
AD backend that evaluation can return `NaN` partials, for example
`Exponential` at `lower = 0` or `LogNormal` at `upper = Inf`, and every later
density, CDF or quantile of the truncated distribution inherits them.

`truncated_ad_safe` drops a bound that is at or beyond the support edge, since
the CDF there is exactly `0` or `1` and carries no derivative. It forms the mass
of the remaining truncation from [`logcdf_ad_safe`](@ref) and
[`logccdf_ad_safe`](@ref), so the tail regimes those hooks cover, including the
log-space `Gamma` and `Beta` rules, apply to the bounds. For a bound in the
right tail the mass is the difference of two survival probabilities, which keeps
its precision where the difference of two CDFs near `1` would not. The result is
a `Distributions.Truncated`, so its `logpdf`, `cdf` and `quantile` are the
stock methods.

The result type follows the data, as it does for `truncated(dist, nothing,
nothing)`: with both bounds dropped the result is `dist` itself, and with one
dropped it is a one-sided `Truncated`. A bound exactly at the support edge is
treated as absent, so its derivative is `0`. That is the derivative from outside
the support. For a density that is positive at the edge, such as a `Uniform`,
the derivative from inside is not `0`; differentiate in a bound strictly inside
the support if you need it.

# Arguments
- `dist`: the distribution to truncate.
- `lower`: the lower bound, or `nothing` for none.
- `upper`: the upper bound, or `nothing` for none.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> d = truncated_ad_safe(Exponential(2.0); lower = 0.0, upper = 5.0);

julia> d.upper, d.lower === nothing
(5.0, true)

julia> truncated_ad_safe(Exponential(2.0); lower = 0.0) === Exponential(2.0)
true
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
    lo = _bound_inside(lower, minimum(dist), <=)
    hi = _bound_inside(upper, maximum(dist), >=)
    return _truncate_by_hooks(dist, lo, hi)
end

function truncated_ad_safe(
        dist::UnivariateDistribution; lower::Union{Real, Nothing} = nothing,
        upper::Union{Real, Nothing} = nothing
    )
    return truncated_ad_safe(dist, lower, upper)
end

# `nothing` for an absent bound, or one at or beyond the support edge `edge`
# (compared on the primal value, so an AD wrapper does not affect the choice);
# otherwise the bound itself.
@inline _bound_inside(::Nothing, edge, _) = nothing
@inline _bound_inside(bound::Real, edge, outside) =
    outside(primal(bound), edge) ? nothing : bound

# The truncation of `dist` with its mass built from the `*_ad_safe` hooks. Each
# method mirrors the stock `truncated` and fills the same `Truncated` fields.
_truncate_by_hooks(dist, ::Nothing, ::Nothing) = dist

function _truncate_by_hooks(dist, ::Nothing, upper::Real)
    logtp = logcdf_ad_safe(dist, upper)
    tp = exp(logtp)
    return Truncated(
        dist, nothing,
        promote(upper, oftype(tp, -Inf), zero(tp), tp, tp, logtp)...
    )
end

function _truncate_by_hooks(dist, lower::Real, ::Nothing)
    loglcdf = _logcdf_below(dist, lower)
    logtp = _logccdf_from(dist, lower)
    lcdf = exp(loglcdf)
    tp = exp(logtp)
    l, loglcdf, lcdf, ucdf, tp, logtp = promote(
        lower, loglcdf, lcdf, one(lcdf), tp, logtp
    )
    return Truncated(dist, l, nothing, loglcdf, lcdf, ucdf, tp, logtp)
end

function _truncate_by_hooks(dist, lower::Real, upper::Real)
    lo, hi = promote(lower, upper)
    loglcdf = _logcdf_below(dist, lo)
    logucdf = logcdf_ad_safe(dist, hi)
    # Past the median the survival difference keeps precision the CDF
    # difference loses, so the mass is taken from the survival side.
    logtp = if primal(loglcdf) > -log(2)
        _logsubexp(_logccdf_from(dist, lo), logccdf_ad_safe(dist, hi))
    else
        _logsubexp(logucdf, loglcdf)
    end
    lcdf = exp(loglcdf)
    ucdf = exp(logucdf)
    tp = exp(logtp)
    return Truncated(
        dist, promote(lo, hi, loglcdf, lcdf, ucdf, tp, logtp)...
    )
end

# `log P(X < x)` and `log P(X ≥ x)`: the CDF and survival at `x`, shifted by the
# point mass at `x` for a discrete distribution.
_logcdf_below(dist, x) = logcdf_ad_safe(dist, x)
function _logcdf_below(dist::DiscreteUnivariateDistribution, x)
    return _logsubexp(logcdf_ad_safe(dist, x), logpdf_ad_safe(dist, x))
end

_logccdf_from(dist, x) = logccdf_ad_safe(dist, x)
function _logccdf_from(dist::DiscreteUnivariateDistribution, x)
    return _logaddexp(logccdf_ad_safe(dist, x), logpdf_ad_safe(dist, x))
end
