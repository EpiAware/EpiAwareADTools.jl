# A count CDF at `u` is a Gamma or Beta one at `k = floor(u)`, evaluated at the
# count law's parameter, so it differentiates in that parameter through the
# rules those already have:
#
#   Poisson(λ)             P(X ≤ k) = P(Gamma(k + 1, 1) > λ)
#   NegativeBinomial(r, p) P(X ≤ k) = P(Beta(r, k + 1) ≤ p)
#   Binomial(n, p)         P(X ≤ k) = P(Beta(k + 1, n - k) > p)

const _CountLaw = Union{Poisson, NegativeBinomial, Binomial}

# The equivalent law, the point it is read at and whether its tails are
# swapped, at `k >= 0`, or `nothing` where the count CDF is 1.
function _count_law(d::Poisson, k)
    T = typeof(float(primal(d.λ)))
    return (Gamma(T(k + 1), one(T); check_args = false), d.λ, true)
end
function _count_law(d::NegativeBinomial, k)
    r = float(d.r)
    return (Beta(r, oftype(r, k + 1); check_args = false), d.p, false)
end
function _count_law(d::Binomial, k)
    k >= d.n && return nothing
    T = typeof(float(primal(d.p)))
    return (Beta(T(k + 1), T(d.n - k); check_args = false), d.p, true)
end

# `same` is the hook asked for and `other` its opposite tail, used when the
# equivalent law swaps them. `below` and `above` are the values off the support.
function _count_hook(
        d::_CountLaw, u::Real, same::F, other::G, below, above
    ) where {F, G}
    T = float(_boundary_type(d, u))
    up = primal(u)
    isnan(up) && return convert(T, NaN)
    up < 0 && return convert(T, below)
    # `floor(Int, up)` needs a value inside the integer range.
    up >= 4.0e18 && return convert(T, above)
    law = _count_law(d, floor(Int, up))
    isnothing(law) && return convert(T, above)
    equivalent, x, swapped = law
    value = swapped ? other(equivalent, x) : same(equivalent, x)
    return _as_float(T, value)
end

function cdf_ad_safe(d::_CountLaw, u::Real)
    return _count_hook(d, u, cdf_ad_safe, ccdf_ad_safe, 0, 1)
end
function ccdf_ad_safe(d::_CountLaw, u::Real)
    return _count_hook(d, u, ccdf_ad_safe, cdf_ad_safe, 1, 0)
end
function logcdf_ad_safe(d::_CountLaw, u::Real)
    return _count_hook(d, u, logcdf_ad_safe, logccdf_ad_safe, -Inf, 0)
end
function logccdf_ad_safe(d::_CountLaw, u::Real)
    return _count_hook(d, u, logccdf_ad_safe, logcdf_ad_safe, 0, -Inf)
end
