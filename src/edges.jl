# Hooks with no rule of their own call the stock function, which at the edge of
# the support often gives `NaN` derivatives, such as `Inf` times zero. The edge
# values do not depend on the parameters, so they are returned as constants.

# Whether a law is known to have no mass at its lower edge. A count and a
# censored law have some, and so may a law from another package, which is then
# asked for its own value there.
_massless(d) = false
function _massless(::D) where {D <: ContinuousUnivariateDistribution}
    return Base.typename(D).module === Distributions
end
_massless(d::Truncated) = _massless(d.untruncated)
_massless(::Distributions.Censored) = false
_massless(d::Distributions.AffineDistribution) = _massless(d.ρ)
_massless(d::MixtureModel) = all(_massless, components(d))

# Whether all of a law's mass is at or below its upper edge. A law from another
# package may keep some at `Inf`, for an event that never occurs.
_proper(::D) where {D} = Base.typename(D).module === Distributions
_proper(d::Truncated) = _proper(d.untruncated)
_proper(d::Distributions.Censored) = _proper(d.uncensored)
_proper(d::Distributions.AffineDistribution) = _proper(d.ρ)
_proper(d::Distributions.OrderStatistic) = _proper(d.dist)
_proper(d::MixtureModel) = all(_proper, components(d))

# An end of the support as a plain number, for comparison only. Reading a scaled
# infinite end from a law on a ReverseDiff tape records `0 * Inf`, which gives a
# `NaN` gradient though the end is only compared, so it is read from the primal
# law there.
function _primal_end(f::F, d::D) where {F, D}
    _holds_tape(d) || return _plain(f(d))
    Base.promote_op(primal_distribution, D) === Union{} &&
        return _taped_end(f, d)
    return _plain(f(primal_distribution(d)))
end
# A law that cannot be rebuilt has its end read as it is. A tracked infinite one
# would give a `NaN` gradient, so ask for the rebuild and let its error through.
function _taped_end(f::F, d) where {F}
    x = f(d)
    _is_taped(x) && isinf(_plain(x)) && primal_distribution(d)
    return _plain(x)
end
# An order statistic has the ends of its law, and does not rebuild.
function _primal_end(f::F, d::Distributions.OrderStatistic) where {F}
    return _primal_end(f, d.dist)
end
# A shifted and scaled law needs only its shift and scale as plain numbers, so
# its inner law need not rebuild.
function _primal_end(::typeof(minimum), d::Distributions.AffineDistribution)
    σ = primal(d.σ)
    x = σ > 0 ? _primal_end(minimum, d.ρ) : _primal_end(maximum, d.ρ)
    return primal(d.μ) + σ * x
end
function _primal_end(::typeof(maximum), d::Distributions.AffineDistribution)
    σ = primal(d.σ)
    x = σ > 0 ? _primal_end(maximum, d.ρ) : _primal_end(minimum, d.ρ)
    return primal(d.μ) + σ * x
end
# `-1` below the support, and at its lower edge where there is no mass there.
# `1` at or above the upper edge of a law with no mass beyond it, and `0`
# otherwise.
function _side(d::D, u::Real) where {D}
    Base.promote_op(minimum, D) === Union{} && return 0
    lower, upper = _primal_end(minimum, d), _primal_end(maximum, d)
    x = _plain(u)
    isnan(x) && return 0
    x >= upper && _proper(d) && return 1
    x < lower && return -1
    return x == lower && _massless(d) ? -1 : 0
end
_is_discrete(d) = false
_is_discrete(::DiscreteUnivariateDistribution) = true

# Whether `map_params` rebuilds a law. The hooks also meet laws from other
# packages, which may not have a method for it.
_rebuilds(::D) where {D} = Base.typename(D).module === Distributions
_rebuilds(d::Truncated) = _rebuilds(d.untruncated)
_rebuilds(d::Distributions.Censored) = _rebuilds(d.uncensored)
_rebuilds(d::Distributions.AffineDistribution) = _rebuilds(d.ρ)
_rebuilds(d::MixtureModel) = all(_rebuilds, components(d))
_rebuilds(::Distributions.OrderStatistic) = false
_rebuilds(::Distributions.DiscreteNonParametric) = false

# The type of a constant edge value. An integer point does not widen it, as it
# does not widen the stock value.
_edge_type(d, v::Real) = _boundary_type(d, v)
_edge_type(d, ::Integer) = float(safe_partype(d))

# A count has no derivative in the point, and a dual is never an integer.
_point(d, v) = _is_discrete(d) ? primal(v) : v

# A law over the whole line is flat only at infinity, so it needs no look at
# its support.
_whole_line(d) = false
function _whole_line(
        ::Union{
            Normal, Distributions.Laplace, Distributions.Logistic,
            Distributions.Cauchy, Distributions.Gumbel,
        }
    )
    return true
end

@inline function _on_whole_line(f::F, below, above, d, v::Real) where {F}
    isinf(_plain(v)) || return f(d, v)
    T = _edge_type(d, v)
    return _off(T, _plain(v) < 0, below, above)
end

# `f(d, v)` inside the support, and the constants `below` and `above` off it.
@inline function _within(f::F, below, above, d, v::Real) where {F}
    _whole_line(d) && return _on_whole_line(f, below, above, d, v)
    side = _side(d, v)
    side == 0 && return f(d, _point(d, v))
    T = _edge_type(d, v)
    return _off(T, side < 0, below, above)
end

@inline _cdf_at(d, v) = _within(cdf, 0, 1, d, v)
@inline _ccdf_at(d, v) = _within(ccdf, 1, 0, d, v)
@inline _logcdf_at(d, v) = _within(logcdf, -Inf, 0, d, v)
@inline _logccdf_at(d, v) = _within(logccdf, 0, -Inf, d, v)

# Whether `x`, within the bounds of a discrete law, is one of its points.
# `insupport` takes only integers for a shifted count.
_on_points(d, x) = Distributions.insupport(d, x)
function _on_points(d::Distributions.AffineDistribution, x)
    return _on_points(d.ρ, (x - primal(d.μ)) / primal(d.σ))
end
_on_points(d::Truncated, x) = _on_points(d.untruncated, x)
function _on_points(d::Distributions.Censored, x)
    at(bound) = bound !== nothing && x == _plain(bound)
    return at(d.lower) || at(d.upper) || _on_points(d.uncensored, x)
end

# Whether `v` is off the support altogether, rather than on an edge. A
# discrete law has no density between its points.
function _outside(d::D, v::Real) where {D}
    Base.promote_op(minimum, D) === Union{} && return false
    x = _plain(v)
    isnan(x) && return false
    (x < _primal_end(minimum, d) || x > _primal_end(maximum, d)) &&
        return true
    # Another package's discrete law may have points `insupport` does not know.
    (_is_discrete(d) && _rebuilds(d)) || return false
    return !_on_points(primal_distribution(d), x)
end

# A density can be finite and depend on the parameters at a finite edge. Where
# it is zero or infinite there, or the point is infinite or off the support, it
# is a constant.
@inline function _density_at(f::F, at_infinity, d, v::Real) where {F}
    _whole_line(d) &&
        return _on_whole_line(f, at_infinity, at_infinity, d, v)
    _ordinary(d, v) && return f(d, _point(d, v))
    return _density_at_edge(f, at_infinity, d, v)
end

# A finite point on the support and, for a law that can be rebuilt, away from
# its finite edges, where the stock function answers.
function _ordinary(d, v::Real)
    (isinf(_plain(v)) || _outside(d, v)) && return false
    return !(_rebuilds(d) && _at_finite_edge(d, v))
end

# Out of line, as Mooncake otherwise pays for these branches on every call.
@noinline function _density_at_edge(f::F, at_infinity, d, v::Real) where {F}
    T = _edge_type(d, v)
    (isinf(_plain(v)) || _outside(d, v)) && return convert(T, at_infinity)::T
    y = f(primal_distribution(d), primal(v))
    (isinf(y) || y == at_infinity) && return convert(T, y)::T
    # A dual point compares with an edge by its derivative too, so the two can
    # disagree about which side it is on.
    r = f(d, _point(d, v))
    return _plain(r) == y ? r : convert(T, y)::T
end
@inline _pdf_at(d, v) = _density_at(pdf, 0, d, v)
@inline _logpdf_at(d, v) = _density_at(logpdf, -Inf, d, v)

function _at_finite_edge(d::D, v::Real) where {D}
    Base.promote_op(minimum, D) === Union{} && return false
    x = _plain(v)
    return x == _primal_end(minimum, d) || x == _primal_end(maximum, d)
end

# The standardised point of a location-scale law. An infinite point has no
# derivative, where `(u - μ) / σ` would give `Inf` times zero.
function _standardise(d, u::Real)
    isinf(primal(u)) && return primal(u) * sign(primal(d.σ))
    return (u - d.μ) / d.σ
end

# Whether a replay of a compiled tape can put `u` on another side of the
# support, which takes a tracked point or a tracked bound.
@inline function _side_can_move(d::D, u::Real) where {D}
    _is_taped(u) && return true
    Base.promote_op(minimum, D) === Union{} && return false
    return _tape_ends(d)
end

# Whether an end of the support is on a tape. Laws that hold others are asked
# by their parts, as reading their ends records arithmetic on the tape.
_tape_ends(d) = _holds_tape((minimum(d), maximum(d)))
function _tape_ends(d::Distributions.AffineDistribution)
    return _holds_tape((d.μ, d.σ)) || _tape_ends(d.ρ)
end
function _tape_ends(d::Truncated)
    return _holds_tape((d.lower, d.upper)) || _tape_ends(d.untruncated)
end
function _tape_ends(d::Distributions.Censored)
    return _holds_tape((d.lower, d.upper)) || _tape_ends(d.uncensored)
end
_tape_ends(d::MixtureModel) = any(_tape_ends, components(d))

# On a compiled tape the side is chosen again on each replay, so where it can
# move the call is one node. `g` must capture nothing for that.
@inline function _edged(g::G, d, u::Real) where {G}
    d isa UnivariateDistribution && _rebuilds(d) && _side_can_move(d, u) &&
        return forward_differentiated(g, d, u)
    return g(d, u)
end
