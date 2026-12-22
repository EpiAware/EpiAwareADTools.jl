@doc raw"""
`f(dist, args...)`, differentiated in forward mode inside a reverse pass.

On a reverse backend the call is one rule: its derivatives come from a
`ForwardDiff` pass through the law's parameters, found with
[`map_params`](@ref), and are pulled back from there. On ReverseDiff it is one
node whose value and derivatives are worked out again on every replay of a
compiled tape, so choices `f` makes from values, such as an integration range,
are made again too. Plain and forward-mode calls are `f(dist, args...)`.

`f` returns a number or a vector of numbers. Everything differentiated must be
a parameter of `dist` or in `args`: `f` must not close over it.

# Arguments
- `f`: the function, which must accept `ForwardDiff.Dual` parameters.
- `dist`: the law.
- `args`: passed to `f`; numbers or arrays of numbers on the tape get
  derivatives too.
"""
function forward_differentiated(f::F, dist, args...) where {F}
    _holds_tape((dist, args)) && return _on_tape(f, dist, args...)
    # A law held in plain bits has a few scalar parameters. Others, such as
    # one with array parameters, are differentiated by the backend as usual.
    # A captured number would get no derivative from a rule.
    isbits(dist) && Base.issingletontype(F) && return _ruled(f, dist, args...)
    return f(dist, args...)
end

# The function the Enzyme and Mooncake rules are written for.
@noinline _ruled(f::F, dist, args...) where {F} = f(dist, args...)

# The ReverseDiff extension adds the method.
function _on_tape end

# Whether anything in `x` is on a ReverseDiff tape. It follows the fields, so
# for concrete types the answer is known when compiling.
_holds_tape(x::Real) = _is_taped(x)
_holds_tape(::AbstractArray{<:Union{AbstractFloat, Integer}}) = false
_holds_tape(x::AbstractArray) = any(_holds_tape, x)
_holds_tape(x::Tuple) = any(_holds_tape, x)
_holds_tape(::Union{Nothing, Type, Function, AbstractString, Symbol}) = false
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
