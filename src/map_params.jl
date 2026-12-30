@doc raw"""
Rebuild a law with `g` applied to each of its real parameters.

The parameters are visited in a fixed order, so a `g` that collects them and a
`g` that hands new values back line up. Integers, such as a `Binomial` trial
count, and absent bounds are left as they are. The law is rebuilt without
argument checks.

A `Truncated` or `Censored` maps its inner law, its bounds and the masses it
stores, each as its own parameter. Add a method for a law of your own whose
`params` do not match a constructor.

# Arguments
- `g`: applied to each real parameter; it returns the replacement value.
- `d`: the law to rebuild.

# Examples
```jldoctest
julia> using EpiAwareADTools: map_params

julia> using Distributions

julia> map_params(x -> 2x, Gamma(2.0, 1.0)) == Gamma(4.0, 2.0)
true

julia> map_params(x -> x + 1, truncated(Normal(0.0, 1.0); upper = 3.0)).upper
4.0
```
"""
map_params(g::G, d) where {G} = _map_family(g, d)

# A parameter, which may be nested as in a mixture.
_map_value(g::G, x::AbstractFloat) where {G} = g(x)
_map_value(g::G, x::Integer) where {G} = x
_map_value(g::G, x::Real) where {G} = g(x)
_map_value(g::G, ::Nothing) where {G} = nothing
_map_value(g::G, x::Tuple) where {G} = map(v -> _map_value(g, v), x)
_map_value(g::G, x::AbstractArray) where {G} = map(v -> _map_value(g, v), x)
_map_value(g::G, d::Distributions.Distribution) where {G} = map_params(g, d)

function _map_family(g::G, d) where {G}
    D = Base.typename(typeof(d)).wrapper
    # `promote_op` answers these when compiling, where `hasmethod` would
    # search at every call.
    Base.promote_op(params, typeof(d)) === Union{} && _no_params(d)
    p = map(v -> _map_value(g, v), params(d))
    Base.promote_op(D, fieldtypes(typeof(p))...) === Union{} &&
        _unreconstructable(d, D)
    return _construct(D, p)
end

struct _Unchecked{D} end
(::_Unchecked{D})(p...) where {D} = D(p...; check_args = false)

# Skip the argument checks where the constructor can.
function _construct(::Type{D}, p::P) where {D, P <: Tuple}
    unchecked = _Unchecked{D}()
    Base.promote_op(unchecked, fieldtypes(P)...) === Union{} && return D(p...)
    return unchecked(p...)
end

function map_params(g::G, d::Truncated) where {G}
    inner = map_params(g, d.untruncated)
    lower = _map_value(g, d.lower)
    upper = _map_value(g, d.upper)
    mass = map(
        v -> _map_value(g, v), (d.loglcdf, d.lcdf, d.ucdf, d.tp, d.logtp)
    )
    return _truncated(inner, lower, upper, mass...)
end

function map_params(g::G, d::Distributions.Censored) where {G}
    return censored(
        map_params(g, d.uncensored);
        lower = _map_value(g, d.lower), upper = _map_value(g, d.upper)
    )
end

function map_params(g::G, d::Distributions.AffineDistribution) where {G}
    μ = _map_value(g, d.μ)
    σ = _map_value(g, d.σ)
    return Distributions.AffineDistribution(
        μ, σ, map_params(g, d.ρ); check_args = false
    )
end

# `g` with zero added. Do not simplify this away.
# Where `g` leaves a value as it is, the compiler turns the rebuild of a
# component into a copy of it, and Enzyme reverse returns zero, with no error,
# after copying an element between `Union` vectors (Enzyme 0.13.242, Julia
# 1.13; an error on 1.12; seen 2026-12-29). The compiler keeps the addition,
# as it turns `-0.0` into `0.0`. The `map_params` scenarios fail if it goes.
struct _Computed{G}
    g::G
end
(c::_Computed)(x) = _plus_zero(c.g(x))
# Only plain floats need this. Tracked and dual numbers pass through.
_plus_zero(y::Base.IEEEFloat) = y + zero(y)
_plus_zero(y) = y

function map_params(g::G, d::MixtureModel) where {G}
    cs = components(d)
    h = isconcretetype(eltype(cs)) ? g : _Computed(g)
    mapped = c -> map_params(h, c)
    # Preallocating at the promoted return type keeps the component vector
    # concretely typed, which `map` does not for a `Union` of component types.
    T = Base.promote_op(mapped, eltype(cs))
    out = Vector{T <: Distributions.Distribution ? T : eltype(cs)}(
        undef, length(cs)
    )
    for i in eachindex(cs)
        out[i] = mapped(cs[i])
    end
    p = map(g, probs(d))
    return MixtureModel(out, Categorical(p; check_args = false))
end

# Out of line so the rebuild path stays a plain dispatch.
@noinline function _no_params(d)
    throw(
        ArgumentError(
            "cannot rebuild a $(typeof(d)): it has no " *
                "`Distributions.params` method. Define `params` for this " *
                "type, or a `map_params` method for it."
        )
    )
end

@noinline function _unreconstructable(d, D)
    throw(
        ArgumentError(
            "cannot rebuild a $(typeof(d)): its `params` do not match a " *
                "`$(D)` constructor. Define a `map_params` method for this " *
                "type."
        )
    )
end
