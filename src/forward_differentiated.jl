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
        y = _with_values(f, dist, args...)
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
    return _with_values(f, dist, args...)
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

# `f(dist, args...)` with each `Constant` taken off, written out in the caller:
# strict Enzyme stops at a function that hands a data vector back, as
# `map(_unwrap, args)` does.
@generated function _with_values(f::F, dist, args::Vararg{Any, N}) where {F, N}
    values = [
        args[i] <: Constant ? :(args[$i].value) : :(args[$i]) for i in 1:N
    ]
    return :(f(dist, $(values...)))
end

# The ReverseDiff extension adds a more specific method, and only a number
# from ReverseDiff reaches it.
_on_tape(args...) = error("a ReverseDiff value without ReverseDiff loaded")

# The ReverseDiff extension adds the method for results on a tape, which makes a
# replay of that tape an error.
_refuse_replay(y) = nothing

# The function the Enzyme and Mooncake rules are written for.
@noinline function _ruled(f::F, dist, args::Vararg{Any, N}) where {F, N}
    return _with_values(f, dist, args...)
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

# Whether every number a type holds is a plain one, which a dual number is not.
@generated _plain_numbers(::Type{T}) where {T} = _only_plain(T)
function _only_plain(@nospecialize(T))
    T <: Union{AbstractFloat, Integer} && return true
    T <: Real && return false
    T <: AbstractArray && return _only_plain(eltype(T))
    isconcretetype(T) || return true
    return all(i -> _only_plain(fieldtype(T, i)), 1:fieldcount(T))
end

# The Enzyme and Mooncake rules differentiate a law's floats, so a second
# derivative, where an outer ForwardDiff pass has put duals in the law or the
# arguments, stops here.
function _refuse_duals(::Type{T}) where {T}
    _plain_numbers(T) && return nothing
    throw(
        ArgumentError(
            "Enzyme and Mooncake reverse cannot differentiate a \
             `forward_differentiated` call over ForwardDiff. Use ForwardDiff \
             over ForwardDiff for this second derivative."
        )
    )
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
# returns a vector and leaves the result itself in `out`. `θ` are the numbers
# with a derivative, and `tied` says that one of them, or one that has none,
# equals one that has, on the other side of the call.
#
# One ForwardDiff pass carries every input, but ForwardDiff settles a comparison
# of equal values by their partials, so a point equal to a constant of the law,
# such as a bound, can fall on the wrong side of it. Where the call is `tied`,
# or the pass disagrees with the plain value, each input is differentiated on
# its own instead.
function _value_and_columns(
        forward::M, call::F, out, θ::Vector{Float64}, tied::Bool,
        config::Vararg{Any, N}
    ) where {M, F, N}
    call(θ)
    y = out[]
    if !tied
        J = forward.jacobian(call, θ, config...)::Matrix{Float64}
        _agrees(forward.value, out[], y) && return y, J
    end
    single = forward.JacobianConfig(call, θ, forward.Chunk{1}())
    return y, forward.jacobian(call, θ, single)::Matrix{Float64}
end

# Whether the values of a pass are the plain ones. Its own function, as the
# type of a result is not known where it is called.
function _agrees(value::V, duals, y) where {V}
    for (a, b) in zip(duals, y)
        isapprox(value(a), b; rtol = 1.0e-10, nans = true) || return false
    end
    return true
end

# Whether any number in `x` equals one of `numbers`.
_among(numbers, x::Real) = x in numbers
_among(numbers, x::AbstractArray) = any(v -> _among(numbers, v), x)
_among(numbers, ::Tuple{}) = false
function _among(numbers, x::Tuple)
    return _among(numbers, first(x)) || _among(numbers, Base.tail(x))
end
_among(numbers, x) = false

# The Enzyme and Mooncake rules take a number result from a law in plain bits
# and number arguments through tuples and one pass of fixed-size duals, which
# allocates nothing and finds no type at run time.
_number_argument(::Union{Real, Nothing, Constant{<:Union{Real, Nothing}}}) =
    true
_number_argument(_) = false
_number_arguments(args::Tuple) = all(_number_argument, args)

# `args` with each float taken in order from `values`, after `used` of them.
_fill_args(values, used) = ()
function _fill_args(values, used, a::T, rest...) where {T <: AbstractFloat}
    value = _as_field(T, values[used + 1])
    return (value, _fill_args(values, used + 1, rest...)...)
end
function _fill_args(values, used, a, rest...)
    return (_unwrap(a), _fill_args(values, used, rest...)...)
end

# The dual numbers of one pass, which the ForwardDiff extension provides. Only
# the rules that load with ForwardDiff call these.
_dual_tag(args...) = error("duals without ForwardDiff loaded")
_dual(args...) = error("duals without ForwardDiff loaded")
_dual_value(args...) = error("duals without ForwardDiff loaded")
_dual_partial(args...) = error("duals without ForwardDiff loaded")

# The value of `f` and its gradient in the floats of `law` and `args`, for
# `law === nothing` in those of `args` alone, with `dist` as it stands.
function _value_and_gradient(f::F, law, dist, args::A) where {F, A <: Tuple}
    inputs = law === nothing ? () : _floats(law)
    n = length(inputs)
    θ = (inputs..., _floats(args)...)
    function call(v)
        d = law === nothing ? dist : _from_fields(law, v)
        return f(d, _fill_args(v, n, args...)...)
    end
    y = call(θ)
    # A comparison of equal values is settled by the partials, as in
    # `_value_and_columns`, so a tie takes each input on its own.
    if !_among(_floats(dist), map(_unwrap, args))
        out = _dual_pass(call, θ, _identity_row)
        isapprox(_dual_value(out), y; rtol = 1.0e-10, nans = true) &&
            return y, _partials(out, θ)
    end
    g = ntuple(Val(length(θ))) do i
        Float64(_dual_partial(_dual_pass(call, θ, _Only(i)), 1))
    end
    return y, g
end

# `call` at duals of `θ`, the partials of input `i` given by `row(i, Val(N))`.
function _dual_pass(call::F, θ::NTuple{N, Float64}, row::R) where {F, N, R}
    Tag = _dual_tag(call)
    return call(ntuple(i -> _dual(Tag, θ[i], row(i, Val(N))), Val(N)))
end

_identity_row(i, ::Val{N}) where {N} = ntuple(j -> Float64(i == j), Val(N))
struct _Only
    input::Int
end
(o::_Only)(i, ::Val) = (Float64(i == o.input),)

function _partials(out, ::NTuple{N, Float64}) where {N}
    return ntuple(i -> Float64(_dual_partial(out, i)), Val(N))
end

# The floats in a law's fields are what a reverse rule differentiates: unlike
# its `params`, they are what the backend holds cotangents for.
#
# The three walks over those fields are generated, each visiting every nested
# field at once. A walk that calls itself for each field is not inferred for a
# law nested two deep, and the Enzyme rule then has no type to return.
_fields(x) = collect(Float64, _floats(x))

@generated _floats(x) = Expr(:tuple, _float_paths!(Any[], x, :x)...)
function _float_paths!(out, @nospecialize(T), path)
    if T <: AbstractFloat
        push!(out, :(Float64($path)))
    elseif !(T <: Union{Integer, Nothing, Constant})
        for i in 1:fieldcount(T)
            _float_paths!(out, fieldtype(T, i), :(getfield($path, $i)))
        end
    end
    return out
end

# `x` with its floats taken in order from `values`, building each struct
# directly, so that a field stored differently from its parameter stays itself.
@generated _from_fields(x, values) = _fill_expr!(Ref(0), x, :x)
function _fill_expr!(used, @nospecialize(T), path)
    if T <: AbstractFloat
        used[] += 1
        return :(_as_field($T, values[$(used[])]))
    end
    (T <: Union{Integer, Nothing} || fieldcount(T) == 0) && return path
    fields = map(1:fieldcount(T)) do i
        _fill_expr!(used, fieldtype(T, i), :(getfield($path, $i)))
    end
    T <: Tuple && return Expr(:tuple, fields...)
    return :(_build($T, $(Expr(:tuple, fields...))))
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

# The number type that holds every number in `x`.
@generated _number_type(x) =
    Expr(:call, :promote_type, Bool, _number_types!(Any[], x)...)
function _number_types!(out, @nospecialize(T))
    if T <: Real
        T <: Integer || push!(out, T)
    elseif T !== Nothing
        for i in 1:fieldcount(T)
            _number_types!(out, fieldtype(T, i))
        end
    end
    return out
end

# `T` with each float type parameter replaced by `S`. Generated, so that a law
# is rebuilt without finding its type at run time, under Enzyme's compiler too.
@generated _retype(::Type{T}, ::Type{S}) where {T, S} = _retyped(T, S)

function _retyped(@nospecialize(T), @nospecialize(S))
    (T isa DataType && !isempty(T.parameters)) || return T
    return T.name.wrapper{map(p -> _retype_parameter(p, S), T.parameters)...}
end
_retype_parameter(@nospecialize(p), @nospecialize(S)) = p
function _retype_parameter(p::Type, @nospecialize(S))
    p <: AbstractFloat && return S
    return _retyped(p, S)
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
