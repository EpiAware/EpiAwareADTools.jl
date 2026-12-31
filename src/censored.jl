# Hooks for a `censored` law: the constants beyond its bounds, the inner law's
# hook between them, and the point masses on them, as `Distributions` has them.

_past(bound, u) = bound !== nothing && primal(u) > primal(bound)
_short(bound, u) = bound !== nothing && primal(u) < primal(bound)
_at(bound, u) = bound !== nothing && primal(u) == primal(bound)

# `below` under the lower bound, `above` from the upper one on, else `f`.
function _censored(f::F, below, above, d, u::Real) where {F}
    T = _edge_type(d, u)
    _short(d.lower, u) && return convert(T, below)::T
    d.upper !== nothing && primal(u) >= primal(d.upper) &&
        return convert(T, above)::T
    return f(d.uncensored, u)
end

_censored_cdf(d, u) = _censored(cdf_ad_safe, 0, 1, d, u)
_censored_ccdf(d, u) = _censored(ccdf_ad_safe, 1, 0, d, u)
_censored_logcdf(d, u) = _censored(logcdf_ad_safe, -Inf, 0, d, u)
_censored_logccdf(d, u) = _censored(logccdf_ad_safe, 0, -Inf, d, u)

function _censored_logpdf(d, x::Real)
    T = _edge_type(d, x)
    (_short(d.lower, x) || _past(d.upper, x)) && return convert(T, -Inf)::T
    inner = d.uncensored
    if _at(d.lower, x)
        _at(d.upper, x) && return zero(T)
        return logcdf_ad_safe(inner, x)
    end
    _at(d.upper, x) || return logpdf_ad_safe(inner, x)
    _is_discrete(inner) || return logccdf_ad_safe(inner, x)
    return _logaddexp(logccdf_ad_safe(inner, x), logpdf_ad_safe(inner, x))
end

function _censored_pdf(d, x::Real)
    T = _edge_type(d, x)
    (_short(d.lower, x) || _past(d.upper, x)) && return zero(T)
    inner = d.uncensored
    if _at(d.lower, x)
        _at(d.upper, x) && return one(T)
        return cdf_ad_safe(inner, x)
    end
    _at(d.upper, x) || return pdf_ad_safe(inner, x)
    _is_discrete(inner) || return ccdf_ad_safe(inner, x)
    return ccdf_ad_safe(inner, x) + pdf_ad_safe(inner, x)
end

for (hook, g) in (
        (:cdf_ad_safe, :_censored_cdf), (:ccdf_ad_safe, :_censored_ccdf),
        (:logcdf_ad_safe, :_censored_logcdf),
        (:logccdf_ad_safe, :_censored_logccdf),
        (:pdf_ad_safe, :_censored_pdf), (:logpdf_ad_safe, :_censored_logpdf),
    )
    @eval $hook(d::Distributions.Censored, u::Real) = _edged($g, d, u)
end

# A continuous law under a negative scale needs `P(X >= z)` and `P(X < z)`,
# which differ from `ccdf` and `cdf` where the law has a point mass.
_has_atoms(d) = false
_has_atoms(::Distributions.Censored) = true
_has_atoms(d::Truncated) = _has_atoms(d.untruncated)
_has_atoms(d::MixtureModel) = any(_has_atoms, components(d))
_has_atoms(d::Distributions.AffineDistribution) = _has_atoms(d.ρ)

function _check_no_atoms(d)
    _has_atoms(d) || return nothing
    throw(
        ArgumentError(
            "a $(nameof(typeof(d))) law with a censored part cannot be " *
                "scaled by a negative number. Censor the scaled law instead."
        )
    )
end

_at_least(d, z) = (_check_no_atoms(d); ccdf_ad_safe(d, z))
_less_than(d, z) = (_check_no_atoms(d); cdf_ad_safe(d, z))
_log_at_least(d, z) = (_check_no_atoms(d); logccdf_ad_safe(d, z))
_log_less_than(d, z) = (_check_no_atoms(d); logcdf_ad_safe(d, z))

# `below` up to the lower bound, `above` past the upper one, else `f`: the
# constants sit on the other side of each bound from those of `_censored`.
function _censored_open(f::F, below, above, d, u::Real) where {F}
    T = _edge_type(d, u)
    d.lower !== nothing && primal(u) <= primal(d.lower) &&
        return convert(T, below)::T
    _past(d.upper, u) && return convert(T, above)::T
    return f(d.uncensored, u)
end

function _at_least(d::Distributions.Censored, z)
    return _censored_open(ccdf_ad_safe, 1, 0, d, z)
end
function _less_than(d::Distributions.Censored, z)
    return _censored_open(cdf_ad_safe, 0, 1, d, z)
end
function _log_at_least(d::Distributions.Censored, z)
    return _censored_open(logccdf_ad_safe, 0, -Inf, d, z)
end
function _log_less_than(d::Distributions.Censored, z)
    return _censored_open(logcdf_ad_safe, -Inf, 0, d, z)
end
