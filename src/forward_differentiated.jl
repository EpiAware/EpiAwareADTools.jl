@doc raw"""
`f(dist, args...)`, differentiated in forward mode inside a reverse pass.

On a reverse backend the call is one rule: its derivatives come from a
`ForwardDiff` pass through the law's parameters, found with
[`map_params`](@ref), and are pulled back from there. On ReverseDiff it is one
node whose value and derivatives are worked out again on every replay of a
compiled tape, so choices `f` makes from values, such as an integration range,
are made again too. Plain and forward-mode calls are `f(dist, args...)`.

`f` returns a number or a vector of numbers. A function with captured values,
whether `f` or one held by `dist`, is not reached by [`map_params`](@ref), so
such a call is differentiated as if `forward_differentiated` were not there.

# Arguments
- `f`: the function, which must accept `ForwardDiff.Dual` parameters.
- `dist`: the law.
- `args`: passed to `f`; numbers or arrays of numbers on the tape get
  derivatives too.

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
function forward_differentiated(f::F, dist, args...) where {F}
    # A number captured by a function, in `f` or held by the law, is not one
    # of the law's parameters, so no rule would give it a derivative. Such a
    # call is differentiated as usual.
    (_captures(typeof(f)) || _captures(typeof(dist))) &&
        return f(dist, args...)
    _holds_tape((dist, args)) && return _on_tape(f, dist, args...)
    # A law held in plain bits has a few scalar parameters. Others, such as
    # one with array parameters, are differentiated by the backend as usual.
    isbits(dist) && return _ruled(f, dist, args...)
    return f(dist, args...)
end

# Whether a type is, or has a field that is, a function with captured values.
# The answer depends only on the type. A field of abstract type could hold one,
# unless it holds numbers.
function _captures(::Type{T}) where {T}
    T <: Union{Number, AbstractArray{<:Number}, Nothing, Type} && return false
    T <: Function && return !Base.issingletontype(T)
    isconcretetype(T) || return false
    return any(_captures, fieldtypes(T))
end

# The function the Enzyme and Mooncake rules are written for.
@noinline _ruled(f::F, dist, args...) where {F} = f(dist, args...)

# The ReverseDiff extension adds a more specific method, and only a number
# from ReverseDiff reaches it.
_on_tape(args...) = error("a ReverseDiff value without ReverseDiff loaded")

# Whether anything in `x` is on a ReverseDiff tape. It follows the fields, so
# for concrete types the answer is known when compiling.
_holds_tape(x::Real) = _is_taped(x)
_holds_tape(::AbstractArray{<:Union{AbstractFloat, Integer}}) = false
_holds_tape(x::AbstractArray) = any(_holds_tape, x)
_holds_tape(x::Tuple) = any(_holds_tape, x)
_holds_tape(::Union{Nothing, Type, AbstractString, Symbol}) = false
function _holds_tape(x::T) where {T}
    return _holds_tape(ntuple(i -> getfield(x, i), Val(fieldcount(T))))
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
