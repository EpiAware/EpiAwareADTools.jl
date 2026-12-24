@doc raw"""
`f(dist, args...)`, differentiated in forward mode inside a reverse pass.

On a reverse backend the call is one rule: its derivatives come from a
`ForwardDiff` pass and are pulled back from there. Enzyme and Mooncake have a
rule for a law held in plain bits, taken in its floating point fields, when
ForwardDiff is loaded. On ReverseDiff the law is rebuilt with
[`map_params`](@ref), which a law of your own needs a method for, and the call
is one node whose value and derivatives are worked out again on every replay of
a compiled tape, so choices `f` makes from values, such as an integration
range, are made again too. Plain and forward-mode calls are `f(dist, args...)`.

`f` returns a number or a vector of numbers. A function with captured values,
whether `f` or one held by `dist`, is not reached by the pass, so such a call
is differentiated as if `forward_differentiated` were not there. A compiled
ReverseDiff tape cannot replay it, and says so, if `dist` holds such a function
or `f` captured numbers on the tape.

# Arguments
- `f`: the function, which must accept `ForwardDiff.Dual` parameters.
- `dist`: the law.
- `args`: passed to `f`; numbers or arrays of numbers on the tape get
  derivatives too. Wrap data in [`Constant`](@ref).

# Examples
```jldoctest
julia> using EpiAwareADTools: forward_differentiated

julia> using Distributions

julia> masses(d, days) = [cdf(d, t) - cdf(d, t - 1) for t in days];

julia> forward_differentiated(masses, LogNormal(1.0, 0.5), 1:3) ==
       masses(LogNormal(1.0, 0.5), 1:3)
true
```
"""
function forward_differentiated(
        f::F, dist, args::Vararg{Any, N}
    ) where {F, N}
    # A number captured by a function, in `f` or held by the law, is not one
    # of the law's numbers, so no rule would give it a derivative. Such a call
    # is differentiated as usual.
    if _captures(typeof(f)) || _captures(typeof(dist))
        y = f(dist, map(_unwrap, args)...)
        # A replay would repeat the branches of the recording, with these
        # captured numbers or this law.
        stale = _holds_tape(f) ||
            _captures(typeof(dist)) && _holds_tape((dist, args))
        stale && _refuse_replay(y)
        return y
    end
    _holds_tape((dist, args)) &&
        return _on_tape(f, dist, map(_unwrap, args)...)
    # A law held in plain bits has a few scalar fields. Others, such as one
    # with array parameters, are differentiated by the backend as usual.
    isbits(dist) && return _ruled(f, dist, args...)
    return f(dist, map(_unwrap, args)...)
end

@doc raw"""
An argument of [`forward_differentiated`](@ref) that carries no derivative,
such as a vector of days that are data. Mooncake cannot tell that for itself,
and differentiates `f` directly when a float array argument is not marked. The
derivative in a marked argument is zero.

# Fields
- `value`: the argument, as `f` receives it.

# Examples
```jldoctest
julia> using EpiAwareADTools: forward_differentiated, Constant

julia> using Distributions

julia> masses(d, days) = [cdf(d, t) - cdf(d, t - 1) for t in days];

julia> forward_differentiated(masses, LogNormal(1.0, 0.5), Constant([1.0])) ==
       masses(LogNormal(1.0, 0.5), [1.0])
true
```
"""
struct Constant{T}
    value::T
end

_unwrap(x) = x
_unwrap(x::Constant) = x.value

# The ReverseDiff extension adds a more specific method, and only a number
# from ReverseDiff reaches it.
_on_tape(args...) = error("a ReverseDiff value without ReverseDiff loaded")

# The ReverseDiff extension adds the method for results on a tape, which makes a
# replay of that tape an error.
_refuse_replay(y) = nothing

# The function the Enzyme and Mooncake rules are written for.
@noinline function _ruled(f::F, dist, args::Vararg{Any, N}) where {F, N}
    return f(dist, map(_unwrap, args)...)
end

# Whether a type is, or has a field that is, a function with captured values.
# Generated, so that the answer costs nothing to find at run time.
@generated _captures(::Type{T}) where {T} = _has_capture(T, Any[])

function _has_capture(@nospecialize(T), seen)
    (T isa DataType && !(T in seen)) || return false
    T <: Union{Number, AbstractArray{<:Number}, Nothing, Type} && return false
    T <: Function && return !Base.issingletontype(T)
    isconcretetype(T) || return false
    push!(seen, T)
    return any(F -> _has_capture(F, seen), fieldtypes(T))
end

# Whether anything in `x` is on a ReverseDiff tape. It follows the fields, so
# for concrete types the answer is known when compiling.
_holds_tape(x::Real) = _is_taped(x)
_holds_tape(::AbstractArray{<:Union{AbstractFloat, Integer}}) = false
# A number on a tape is not held in plain bits, so elements that are, such as
# the components of a mixture, are ruled out by their type.
function _holds_tape(x::AbstractArray{T}) where {T}
    return !_plain_bits(T) && any(_holds_tape, x)::Bool
end
# Not `any`, which Mooncake crashes on for mixed types under coverage.
_holds_tape(x::AbstractDict) = any(_holds_tape, values(x))::Bool
_holds_tape(::Tuple{}) = false
function _holds_tape(x::Tuple)
    return _holds_tape(first(x))::Bool || _holds_tape(Base.tail(x))::Bool
end
_holds_tape(::Union{Nothing, Type, AbstractString, Symbol}) = false
@generated function _holds_tape(x::T) where {T}
    checks = [:(_holds_tape(getfield(x, $i))) for i in 1:fieldcount(T)]
    return foldr((a, b) -> :($a || $b), checks; init = false)
end

# Whether every type `T` covers, a union included, is held in plain bits.
@generated _plain_bits(::Type{T}) where {T} = _all_bits(T)
function _all_bits(@nospecialize(T))
    T isa Union && return _all_bits(T.a) && _all_bits(T.b)
    return isbitstype(T)
end

# The value of `call` at `θ` and its Jacobian, for the reverse rules. `call`
# returns a vector and leaves the result itself in `out`. The first `n` of `θ`
# are the law's numbers and `args` the plain arguments.
#
# One ForwardDiff pass carries every input, but ForwardDiff settles a comparison
# of equal values by their partials, so a point equal to a constant of the law,
# such as a bound, can fall on the wrong side of it. An input tied in that way,
# an argument equal to a number of the law or the other way round, has a pass
# to itself and the others share one. Where the shared pass still disagrees
# with the plain value, every input has a pass to itself.
function _value_and_columns(
        forward::M, call::F, out, θ::Vector{Float64}, n::Int, args::A
    ) where {M, F, A}
    call(θ)
    y = out[]
    if !_among(view(θ, 1:n), args)
        J = forward.jacobian(call, θ)::Matrix{Float64}
        _same_value(forward, out[], y) && return y, J
        return y, _each_column(forward, call, θ)
    end
    # The law's numbers come first in `θ`.
    n = length(numbers)
    tied = [i <= n ? _among(θ[i], args) : θ[i] in numbers for i in eachindex(θ)]
    J = Matrix{Float64}(undef, length(y), length(θ))
    shared = findall(!, tied)
    if !isempty(shared)
        J[:, shared] = _columns(forward, call, θ, shared)
        _same_value(forward, out[], y) ||
            return y, _each_column(forward, call, θ)
    end
    for i in findall(tied)
        J[:, i] = _columns(forward, call, θ, [i])
    end
    return y, J
end

# Whether the value a pass worked out is the plain one.
function _same_value(forward::M, dual, plain) where {M}
    same(a, b) = isapprox(forward.value(a), b; rtol = 1.0e-10, nans = true)
    return all(splat(same), zip(dual, plain))
end

# The Jacobian in the inputs at `indices` alone, in one pass.
function _columns(forward::M, call::F, θ, indices) where {M, F}
    function some(v)
        w = Vector{eltype(v)}(θ)
        w[indices] = v
        return call(w)
    end
    return forward.jacobian(some, θ[indices])::Matrix{Float64}
end

function _each_column(forward::M, call::F, θ) where {M, F}
    config = forward.JacobianConfig(call, θ, forward.Chunk{1}())
    return forward.jacobian(call, θ, config)::Matrix{Float64}
end

# Whether any number in `x` equals one of `numbers`.
_among(numbers, x::Real) = x in numbers
_among(numbers, x::AbstractArray) = any(v -> _among(numbers, v), x)
_among(numbers, ::Tuple{}) = false
function _among(numbers, x::Tuple)
    return _among(numbers, first(x)) || _among(numbers, Base.tail(x))
end
_among(numbers, x) = false

# The floats in a law's fields, which are what a reverse rule differentiates:
# unlike its `params`, they are what the backend holds cotangents for.
_fields!(out, x::AbstractFloat) = push!(out, x)
_fields!(out, ::Union{Integer, Nothing}) = out
function _fields!(out, x::T) where {T}
    for i in 1:fieldcount(T)
        _fields!(out, getfield(x, i))
    end
    return out
end
_fields(x) = _fields!(Float64[], x)

# `x` with its floats taken in order from `values`, building each struct
# directly, so that a field stored differently from its parameter stays itself.
_from_fields(x, values) = _refill(x, values, Ref(0))
_refill(x::T, values, used) where {T <: AbstractFloat} =
    _as_field(T, values[used[] += 1])
_refill(x::Union{Integer, Nothing}, values, used) = x
_refill(x::Tuple, values, used) = map(v -> _refill(v, values, used), x)
@generated function _refill(x::T, values, used) where {T}
    fieldcount(T) == 0 && return :x
    names = [Symbol(:f, i) for i in 1:fieldcount(T)]
    fills = [
        :($(names[i]) = _refill(getfield(x, $i), values, used))
            for i in 1:fieldcount(T)
    ]
    return quote
        $(fills...)
        _build(T, ($(names...),))
    end
end

_as_field(::Type{T}, v::Union{Float16, Float32, Float64}) where {T} = T(v)
_as_field(::Type{T}, v) where {T} = v

# A `T` around new field values, whose types change its type parameters.
function _build(::Type{T}, fields::F) where {T, F <: Tuple}
    fieldtypes(F) == fieldtypes(T) && return _new(T, fields)
    eltype_of = promote_type(map(_number_type, fields)...)
    return _new(_retype(T, eltype_of), fields)
end
@generated function _new(::Type{R}, fields::Tuple) where {R}
    return Expr(:new, R, [:(getfield(fields, $i)) for i in 1:fieldcount(R)]...)
end

_number_type(x::AbstractFloat) = typeof(x)
_number_type(x::Real) = x isa Integer ? Bool : typeof(x)
_number_type(x::Tuple) = promote_type(Bool, map(_number_type, x)...)
_number_type(::Nothing) = Bool
function _number_type(x::T) where {T}
    fieldcount(T) == 0 && return Bool
    return promote_type(
        Bool, ntuple(i -> _number_type(getfield(x, i)), fieldcount(T))...
    )
end

# `T` with each float type parameter replaced by `S`.
function _retype(::Type{T}, ::Type{S}) where {T, S}
    (T isa DataType && !isempty(T.parameters)) || return T
    return T.name.wrapper{map(p -> _retype_parameter(p, S), T.parameters)...}
end
_retype_parameter(p, S) = p
function _retype_parameter(p::Type, ::Type{S}) where {S}
    p <: AbstractFloat && return S
    return _retype(p, S)
end

# The parameters of a law in the order `map_params` visits them.
function _parameters(dist, ::Type{T} = Any) where {T}
    out = T[]
    map_params(dist) do x
        push!(out, x)
        return x
    end
    return out
end

# `dist` with its parameters replaced, in order, by `values`.
function _with_parameters(dist, values)
    next = Ref(firstindex(values) - 1)
    return map_params(dist) do _
        next[] += 1
        return values[next[]]
    end
end
