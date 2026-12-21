# The reparameterisation trick and common random numbers. Differentiating a
# quantity built from a random draw only makes sense when the draw is held fixed
# while the parameters vary. `fixed_draw` pins a draw, and `ad_eltype` resolves
# the element type that a parameter-dependent accumulator should start at, so a
# derivative threaded through it is not severed.

@doc """
Pin a draw as a fixed realisation that is not differentiated.

`fixed_draw(x)` strips any AD wrapper from `x` with [`primal`](@ref), and
accepts what `primal` does: a `Real`, or a `Tuple` or `AbstractArray` of such,
so one draw or a batch of them pins the same way.

It only guards against a wrapper that survives the sampling step, for example a
sampler that reads `Dual`-valued bounds and returns a `Dual`. The draw must
already be independent of the differentiated parameters, generated from their
`primal` values or before they vary, or the gradient is wrong. See
[`ad_eltype`](@ref) for the type an accumulator combined with a fixed draw
should start at.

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
Resolve the element type a parameter-dependent accumulator should start at.

A running total, or a buffer, that collects terms depending on differentiated
parameters must carry the parameters' own AD type from the first term. Starting
it at `Float64` works until a differentiated term meets it. ForwardDiff and
ReverseDiff thread a wrapper type (a `Dual`, a `TrackedReal`) through the
computation, and writing that wrapper into a `Float64` slot raises a
`MethodError`.

`ad_eltype(x)` returns `typeof(x)` for a `Real`, so `zero(ad_eltype(3.0))` is
`0.0` when nothing is differentiated. For a `Tuple` or `AbstractArray` it
returns the `promote_type` of the elements, so a differentiated parameter mixed
with a `fixed_draw` constant gives the differentiated type. Enzyme and Mooncake
trace plain `Float64` code, so on those backends it is always `Float64`.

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
safe_partype(d::Distributions.Distribution) = partype(d)
# `partype` of a mixture does not infer, so promote over the components and the
# weights, which does for a concrete or a `Union` component type.
function safe_partype(d::Distributions.UnivariateMixture)
    return promote_type(
        mapreduce(safe_partype, promote_type, Distributions.components(d)),
        eltype(Distributions.probs(d))
    )
end
safe_partype(d::Real) = typeof(d)
safe_partype(d::AbstractArray{T}) where {T <: Real} = T
@inline safe_partype(d) = _fold_field_partypes(d, Val(fieldcount(typeof(d))))

_fold_field_partypes(::Any, ::Val{0}) = Float64
@inline function _fold_field_partypes(d, ::Val{N}) where {N}
    ts = ntuple(i -> _field_partype(getfield(d, i)), Val(N))
    T = foldl(promote_type, ts; init = Union{})
    return T === Union{} ? Float64 : T
end

_field_partype(x::Real) = typeof(x)
_field_partype(x::AbstractArray{T}) where {T <: Real} = T
_field_partype(x::Distributions.Distribution) = partype(x)
_field_partype(::Any) = Union{}
