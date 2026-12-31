# The reparameterisation-trick / common-random-numbers complement to the
# tape-strip pair.
# Differentiating a quantity built from a random draw only makes sense when
# the draw is held fixed while the parameters vary against it; otherwise the
# derivative is meaningless rather than merely noisy. `primal` already
# strips a genuinely non-differentiable hyperparameter off the tape; this
# file gives the matching pair for the OTHER direction: pin a draw as a
# fixed realisation (`fixed_draw`), and resolve the element type a
# parameter-dependent accumulator should be seeded at so a derivative
# threaded through it is not silently severed (`ad_eltype`).

@doc """
Pin a draw as a fixed, non-differentiated realisation for the
reparameterisation trick.

Differentiating a quantity built from a random draw only makes sense when
the draw is held fixed while the parameters vary against it — the
common-random-numbers discipline. `fixed_draw(x)` strips any AD wrapper
from `x` via [`primal`](@ref): the identical mechanism `primal` already
applies to a non-differentiable hyperparameter, given a distinct name here
because the value being frozen is a REALISED DRAW, not a structural
hyperparameter. It accepts exactly what `primal` does — a plain `Real`
(returned unchanged, keeping its own float type), or a `Tuple`/
`AbstractArray` of such, stripped elementwise and recursively — so a
single draw or a whole batch of them pins the same way.

CAUTION — `fixed_draw` only guards against an AD wrapper that survives the
sampling step itself (for example a distribution whose sampler reads its
`Dual`-valued bounds and returns a `Dual`). It does NOT by itself
implement the common-random-numbers discipline: the draw must already be
independent of the differentiated parameters — generated from their
`primal` values, or before the parameters vary at all — or the resulting
gradient is wrong rather than merely imprecise. See [`ad_eltype`](@ref)
for the matching half: the type a parameter-dependent accumulator
combined with a fixed draw should be seeded at.

# Arguments
- `x`: the draw, or a container of draws, to pin as a constant.

# Examples
```jldoctest
julia> using EpiAwareADTools: fixed_draw

julia> z = fixed_draw(rand(3));

julia> length(z)
3
```

# See also
- [`primal`](@ref): the mirror-image tape-strip this delegates to
- [`ad_eltype`](@ref): the matching accumulator element-type resolver
"""
fixed_draw(x) = primal(x)

@doc """
Resolve the element type a parameter-dependent accumulator should be
seeded at, so a derivative threaded through it is not silently severed.

Accumulating a quantity that depends on differentiated parameters — for
example summing per-draw contributions against a set of
[`fixed_draw`](@ref) realisations — needs its running total, or any
buffer it is written into, to carry the parameters' own AD-wrapped type
from the FIRST term onward. Seeding it with a plain `Float64` `zero`, or
preallocating a buffer at `Float64`, works only until a differentiated
term is combined with it: ForwardDiff and ReverseDiff (tape mode) each
thread their own wrapper type (a `Dual`, a `TrackedReal`) through the live
computation, and writing that wrapper into a concretely-`Float64`-typed
slot raises a `MethodError` rather than quietly losing the derivative.

`ad_eltype(x)` returns the type to seed with: `typeof(x)` for a plain
`Real` (so `zero(ad_eltype(3.0)) === 0.0` when nothing is differentiated),
and the `promote_type` across a `Tuple`'s or `AbstractArray`'s elements
otherwise, so a caller mixing a differentiated parameter alongside a
`fixed_draw` constant in the same container still resolves to the wider,
differentiated type. Enzyme and Mooncake trace plain `Float64` code by
source transformation rather than threading a wrapper type through the
primal computation, so `ad_eltype` is a harmless no-op — always
`Float64` — on those two backends; it does the real work on ForwardDiff
and ReverseDiff, where the parameter genuinely carries a different
runtime type.

# Arguments
- `x`: the differentiated parameter(s): a `Real`, or a `Tuple`/
  `AbstractArray` of such (mixed types promoted to their common type).

# Examples
```jldoctest
julia> using EpiAwareADTools: ad_eltype, fixed_draw

julia> T = ad_eltype(3.0);

julia> total = zero(T);

julia> for zi in fixed_draw.([0.1, 0.4, 0.9])
           total += zi
       end

julia> round(total; digits = 1)
1.4
```

# See also
- [`fixed_draw`](@ref): the matching realisation-pinning half
- [`primal`](@ref): the tape-strip discipline `fixed_draw` reuses
"""
ad_eltype(x::Real) = typeof(x)

ad_eltype(t::Tuple) = promote_type(map(ad_eltype, t)...)

function ad_eltype(a::AbstractArray)
    isempty(a) && return eltype(a)
    return mapreduce(ad_eltype, promote_type, a)
end

@doc """
    safe_partype(d)

The element type that the parameters of `d` carry, so a buffer or accumulator
built from `d` can hold a ForwardDiff dual or a ReverseDiff tracked value.

A `Distribution` gives `Distributions.partype(d)`, a `Real` its own type and
an array its element type.
`partype` is `Float64` for a law with no method of its own, such as
`SurvivalDistributions.GeneralizedGamma`, so where it is `Float64` the types of
the law's fields are promoted with it.
Any other value gives the promoted type of its fields that are one of those
three, or `Float64` when it has none.
A package that wraps distributions adds a method for its own type.

# Examples
```jldoctest
julia> using EpiAwareADTools: safe_partype

julia> using Distributions: Gamma

julia> safe_partype(Gamma(2.0f0, 1.0f0))
Float32

julia> safe_partype(2.5)
Float64
```
"""
@inline function safe_partype(d::Distributions.Distribution)
    P = partype(d)
    # `Float64` is also the fallback for a law with no method of its own.
    P === Float64 || return P
    return promote_type(P, _fold_field_partypes(d))
end
# `partype` of a mixture does not infer, so promote over the components and the
# weights, which does for a concrete or a `Union` component type.
function safe_partype(d::Distributions.UnivariateMixture)
    return promote_type(
        mapreduce(safe_partype, promote_type, Distributions.components(d)),
        eltype(Distributions.probs(d))
    )
end
# These ask `partype` of what they hold, which does not infer for a mixture.
function safe_partype(d::Distributions.Truncated{<:Any, <:Any, T}) where {T}
    return promote_type(safe_partype(d.untruncated), T)
end
function safe_partype(d::Distributions.Censored{<:Any, <:Any, T}) where {T}
    return promote_type(safe_partype(d.uncensored), T)
end
function safe_partype(d::Distributions.AffineDistribution{T}) where {T}
    return promote_type(safe_partype(d.ρ), T)
end
safe_partype(d::Real) = typeof(d)
safe_partype(d::AbstractArray{T}) where {T <: Real} = T
@inline safe_partype(d) = _fold_field_partypes(d)

# Written out field by field: a fold over closures loses inference on a law
# that holds other laws in two fields, or inside a mixture or an affine law.
@generated function _fold_field_partypes(d)
    promoted = :(Union{})
    for i in 1:fieldcount(d)
        promoted = :(promote_type($promoted, _field_partype(getfield(d, $i))))
    end
    return quote
        T = $promoted
        return T === Union{} ? Float64 : T
    end
end

_field_partype(x::Real) = typeof(x)
_field_partype(x::AbstractArray{T}) where {T <: Real} = T
_field_partype(x::Distributions.Distribution) = safe_partype(x)
_field_partype(::Any) = Union{}
