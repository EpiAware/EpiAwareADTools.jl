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

# A constructor and the parameters it takes. The `Binomial` trial count is an
# integer, so it is not one of them.
_rebuild(d::Poisson) = (λ -> Poisson(λ; check_args = false), (d.λ,))
function _rebuild(d::NegativeBinomial)
    return ((r, p) -> NegativeBinomial(r, p; check_args = false), (d.r, d.p))
end
_rebuild(d::Binomial) = (p -> Binomial(d.n, p; check_args = false), (d.p,))

# `same` is the hook asked for and `other` its opposite tail, used when the
# equivalent law swaps them. `below` and `above` are the values off the support.
function _count_value(
        d::_CountLaw, u::Real, same::F, other::G, below, above
    ) where {F, G}
    T = float(_boundary_type(d, u))
    up = _plain(u)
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

# The count is read from `u`, so a compiled tape reads it again on each replay.
function _count_hook(
        d::_CountLaw, u::Real, same::F, other::G, below, above
    ) where {F, G}
    # An integer point does not widen the law's number type.
    v = u isa Integer ? convert(float(safe_partype(d)), u) : u
    # Only a compiled tape needs the law rebuilt on each replay.
    _holds_tape((d, v)) ||
        return _count_value(d, v, same, other, below, above)
    build, ps = _rebuild(d)
    return _replayed(v, ps...) do x, p...
        _count_value(build(p...), x, same, other, below, above)
    end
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

# At an end of its support a count has a closed form, which the stock call gives
# a slope of `NaN` or zero where the rate or chance is exactly zero or one. The
# choice is made on the count alone, so a compiled tape replays it rightly.
# Adding `zero(x)` to the parameter gives the number type the stock call would.
_count_logpdf(d::_CountLaw, x) = logpdf(d, x)
function _count_logpdf(d::Poisson, x)
    iszero(_plain(x)) && return -(d.λ + zero(x))
    return logpdf(d, x)
end
function _count_logpdf(d::Binomial, x)
    k = _plain(x)
    iszero(d.n) && iszero(k) && return zero(d.p + zero(x))
    iszero(k) && return d.n * log1p(-(d.p + zero(x)))
    k == d.n && return d.n * log(d.p + zero(x))
    return logpdf(d, x)
end
_count_pdf(d::_CountLaw, x) = pdf(d, x)
function _count_pdf(d::Poisson, x)
    iszero(_plain(x)) && return exp(-(d.λ + zero(x)))
    return pdf(d, x)
end
function _count_pdf(d::Binomial, x)
    k = _plain(x)
    iszero(d.n) && iszero(k) && return one(d.p + zero(x))
    iszero(k) && return (1 - (d.p + zero(x)))^d.n
    k == d.n && return (d.p + zero(x))^d.n
    return pdf(d, x)
end
@inline _logpdf_at(d::_CountLaw, v) = _density_at(_count_logpdf, -Inf, d, v)
@inline _pdf_at(d::_CountLaw, v) = _density_at(_count_pdf, 0, d, v)

# The stock density of a count is right elsewhere wherever it is not zero, and
# there it is a constant. A compiled tape takes the general route, which looks
# again.
@inline function logpdf_ad_safe(d::_CountLaw, x::Real)
    _holds_tape((d, x)) && return _edged(_logpdf_at, d, x)
    # Enzyme differentiates the stock call at infinity to `NaN`.
    isinf(_plain(x)) && return convert(_edge_type(d, x), -Inf)
    r = _count_logpdf(d, x)
    return isinf(_plain(r)) ? oftype(r, -Inf) : r
end
@inline function pdf_ad_safe(d::_CountLaw, x::Real)
    _holds_tape((d, x)) && return _edged(_pdf_at, d, x)
    # Enzyme differentiates the stock call at infinity to `NaN`.
    isinf(_plain(x)) && return convert(_edge_type(d, x), 0)
    r = _count_pdf(d, x)
    return iszero(primal(r)) ? zero(r) : r
end
