module EpiAwareADToolsReverseDiffExt

import EpiAwareADTools: primal, track_rrule, primal_distribution,
    _primal_quantile, _replayed, _is_taped, _held_on_tape,
    _holds_tape, _hold_sign,
    _on_tape, _parameters, _with_parameters,
    _value_and_columns, _among, _refuse_replay, _gamma_cdf, _gamma_logccdf,
    _beta_cdf, _skellam_cdf, _gamma_logcdf, _beta_logcdf, _beta_logccdf,
    matrix_exp, matrix_expm1, psd_sqrt, matrix_exp_scaled, _exp_scaled_packed,
    truncated_ad_safe
using ChainRulesCore: ChainRulesCore
using ReverseDiff: ReverseDiff, TrackedReal, TrackedArray
using Distributions: Distributions, Distribution, Truncated, params, quantile

# Strip a ReverseDiff `TrackedReal` to its primal value. Reading `.value` off
# the tape entry does not record an operation, so a value stripped this way
# stays a constant — exactly the intended behaviour for a non-differentiable
# hyperparameter.
primal(x::TrackedReal) = primal(ReverseDiff.value(x))

_is_taped(::TrackedReal) = true
# Iterating a `TrackedArray` to look for tracked numbers would record on it.
_holds_tape(::TrackedArray) = true

# The function of a tape instruction recorded by `track_rrule`.
struct _Replayed{F}
    f::F
end

# `ReverseDiff.@grad_from_chainrules` keeps the pullback of the recording, so a
# replayed compiled tape returns the derivatives of the first point. This node
# calls the function and its `rrule` again at the current values.
function track_rrule(f::F, args...) where {F}
    tp = ReverseDiff.tape(args...)
    output = ReverseDiff.track(f(map(ReverseDiff.value, args)...), tp)
    ReverseDiff.record!(
        tp, ReverseDiff.SpecialInstruction, _Replayed(f), args, output
    )
    return output
end

@noinline function ReverseDiff.special_forward_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Replayed}
    )
    foreach(ReverseDiff.pull_value!, instruction.input)
    values = map(ReverseDiff.value, instruction.input)
    ReverseDiff.value!(instruction.output, instruction.func.f(values...))
    return nothing
end

@noinline function ReverseDiff.special_reverse_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Replayed}
    )
    values = map(ReverseDiff.value, instruction.input)
    _, pullback = ChainRulesCore.rrule(instruction.func.f, values...)
    cotangents = Base.tail(pullback(ReverseDiff.deriv(instruction.output)))
    foreach(ReverseDiff._add_to_deriv!, instruction.input, cotangents)
    ReverseDiff.unseed!(instruction.output)
    return nothing
end

# The plain root the quantile rules start from. It carries no derivative, but
# it has to be solved again when a compiled tape is replayed, or the Newton
# steps start from the root of the first point.
struct _Root{D, P}
    dist::D
    p::P
end

_solve(root::_Root) = quantile(primal_distribution(root.dist), primal(root.p))

# The tracked numbers among the parameters, which may be nested as in a mixture.
_tracked!(leaves, x::TrackedReal) = push!(leaves, x)
_tracked!(leaves, x::Real) = leaves
_tracked!(leaves, d::Distribution) = _tracked!(leaves, params(d))
function _tracked!(leaves, xs::Union{Tuple, AbstractArray})
    foreach(x -> _tracked!(leaves, x), xs)
    return leaves
end

function _primal_quantile(dist, p::Real, ::Type{T}) where {T <: TrackedReal}
    root = _Root(dist, p)
    leaves = Tuple(_tracked!(Any[], (params(dist), p)))
    tp = ReverseDiff.tape(leaves...)
    output = ReverseDiff.track(float(_solve(root)), tp)
    ReverseDiff.record!(
        tp, ReverseDiff.SpecialInstruction, root, leaves, output
    )
    return output
end

@noinline function ReverseDiff.special_forward_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Root}
    )
    foreach(ReverseDiff.pull_value!, instruction.input)
    ReverseDiff.value!(instruction.output, _solve(instruction.func))
    return nothing
end

@noinline function ReverseDiff.special_reverse_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Root}
    )
    ReverseDiff.unseed!(instruction.output)
    return nothing
end

# A node for a call that a replay cannot make again.
struct _Unreplayable end

_refuse_replay(y::Union{TrackedReal, TrackedArray}) =
    _refuse_on(ReverseDiff.tape(y))
_refuse_replay(y::AbstractArray{<:TrackedReal}) =
    _refuse_on(ReverseDiff.tape(y...))

function _refuse_on(tp)
    ReverseDiff.record!(
        tp, ReverseDiff.SpecialInstruction, _Unreplayable(), (), nothing
    )
    return nothing
end

@noinline function ReverseDiff.special_forward_exec!(
        ::ReverseDiff.SpecialInstruction{_Unreplayable}
    )
    throw(
        ArgumentError(
            "`forward_differentiated` cannot replay a compiled tape through a \
            function with captured values, as that would repeat the recording. \
            Hold the values as numbers of the law, which `map_params` visits, \
            or use `AutoReverseDiff(compile = false)`."
        )
    )
end

ReverseDiff.special_reverse_exec!(
    ::ReverseDiff.SpecialInstruction{_Unreplayable}
) = nothing

# A node that stops a replay where a scale has changed sign. It lists no input,
# as the reverse pass would otherwise visit it.
struct _SameSign{T <: TrackedReal}
    σ::T
    positive::Bool
end

function _hold_sign(σ::TrackedReal, positive)
    ReverseDiff.record!(
        ReverseDiff.tape(σ), ReverseDiff.SpecialInstruction,
        _SameSign(σ, positive), (), nothing
    )
    return nothing
end

@noinline function ReverseDiff.special_forward_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_SameSign}
    )
    node = instruction.func
    ReverseDiff.pull_value!(node.σ)
    (primal(node.σ) > 0) == node.positive || throw(
        ArgumentError(
            "the scale of a location-scale law changed sign on a replayed \
            compiled ReverseDiff tape, which keeps the tail it recorded. \
            Record the tape where the scale has that sign, or use \
            `AutoReverseDiff(compile = false)`."
        )
    )
    return nothing
end

ReverseDiff.special_reverse_exec!(
    ::ReverseDiff.SpecialInstruction{<:_SameSign}
) = nothing

# The node `_replayed` records: the function and, by ForwardDiff, its
# derivatives are worked out again from the current values on every pass.
struct _Retraced{F}
    f::F
end

function _replayed(f::F, args::Vararg{Real, N}) where {F, N}
    any(a -> a isa TrackedReal, args) || return f(args...)
    tp = ReverseDiff.tape(args...)
    output = ReverseDiff.track(f(map(ReverseDiff.value, args)...), tp)
    ReverseDiff.record!(
        tp, ReverseDiff.SpecialInstruction, _Retraced(f), args, output
    )
    return output
end

@noinline function ReverseDiff.special_forward_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Retraced}
    )
    foreach(ReverseDiff.pull_value!, instruction.input)
    values = map(ReverseDiff.value, instruction.input)
    ReverseDiff.value!(instruction.output, instruction.func.f(values...))
    return nothing
end

@noinline function ReverseDiff.special_reverse_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Retraced}
    )
    values = promote(map(ReverseDiff.value, instruction.input)...)
    f = instruction.func.f
    partials = ReverseDiff.ForwardDiff.gradient(
        v -> f(v...), collect(values)
    )
    seed = ReverseDiff.deriv(instruction.output)
    foreach(
        (x, ∂) -> ReverseDiff._add_to_deriv!(x, seed * ∂),
        instruction.input, Tuple(partials)
    )
    ReverseDiff.unseed!(instruction.output)
    return nothing
end

# Whether `x` is fitted. A constant promoted to the type of the fitted numbers
# is a tracked number too, but is on no tape and comes from no array.
_is_fitted(x) = false
function _is_fitted(x::TrackedReal)
    return ReverseDiff.tape(x) !== ReverseDiff.NULL_TAPE ||
        ReverseDiff.hasorigin(x)
end

# A whole call as one node. The value and Jacobian come from one `ForwardDiff`
# pass over the law's parameters and the tracked arguments, on every replay.
# `law` and `args` are kept only for their shape; `slots` says which arguments
# take their values from the tape.
struct _Forward{F, D, A, S}
    f::F
    law::D
    args::A
    slots::S
    n::Int
    fitted::Vector{Int}
    jacobian::Base.RefValue{Matrix{Float64}}
    # Building one is a large part of a replay, so the first is kept.
    config::Base.RefValue{Any}
end

const _TapedArg = Union{
    TrackedReal, TrackedArray, AbstractArray{<:TrackedReal},
}

_value(x) = x
_value(x::Union{TrackedReal, TrackedArray}) = ReverseDiff.value(x)
_value(x::AbstractArray{<:TrackedReal}) = map(ReverseDiff.value, x)

# `_value` of each leaf: the law's `n` parameters first, then each taped
# argument.
function _arguments(node::_Forward, values)
    used = Ref(node.n)
    args = map(node.args, node.slots) do arg, taped
        taped || return arg
        arg isa Real && return values[used[] += 1]
        first = used[] + 1
        used[] += length(arg)
        return reshape(values[first:used[]], size(arg))
    end
    return args
end

function _evaluate(node::_Forward, values)
    args = _arguments(node, values)
    return node.f(_with_parameters(node.law, values), args...)
end

# A `Truncated` stores the mass it keeps, which a compiled tape works out again
# by the formula that was picked at its recording. Away from there that can be
# wrong, and the tape cannot be put right from inside this node.

# Whether a value of type `T` can hold a `Truncated`. Generated, so that a law
# that cannot costs nothing.
@generated _may_truncate(::Type{T}) where {T} = _truncates(T, Any[])

function _truncates(@nospecialize(T), seen)
    T === Union{} && return false
    T <: Union{Number, AbstractArray{<:Number}, Nothing, Function, Type} &&
        return false
    T <: Truncated && return true
    (T isa DataType && isconcretetype(T)) || return true
    T in seen && return false
    push!(seen, T)
    T <: AbstractArray && return _truncates(eltype(T), seen)
    return any(F -> _truncates(F, seen), fieldtypes(T))
end

# Look for a `Truncated` in `x`, one field at a time.
@generated function _check_masses(x::T) where {T}
    _truncates(T, Any[]) || return :(nothing)
    T <: Truncated && return :(_check_mass(x))
    T <: AbstractArray && return :(foreach(_check_masses, x))
    checks = [:(_check_masses(getfield(x, $i))) for i in 1:fieldcount(T)]
    return Expr(:block, checks..., :(nothing))
end

function _check_mass(d::Truncated)
    _check_masses(d.untruncated)
    fresh = truncated_ad_safe(d.untruncated; lower = d.lower, upper = d.upper)
    close = isapprox(
        d.logtp, fresh.logtp; rtol = 1.0e-6, atol = 1.0e-10, nans = true
    )
    close && return nothing
    throw(
        ArgumentError(
            "a compiled ReverseDiff tape keeps a log mass of $(d.logtp) for \
            a truncated $(nameof(typeof(d.untruncated))) law, where it is \
            $(fresh.logtp). Build the law with `truncated_ad_safe` in place \
            of `truncated`, or use `AutoReverseDiff(compile = false)`."
        )
    )
end

# Only a replay can leave a mass behind, as recording has just worked it out.
function _check_replayed(node::_Forward, values)
    _may_truncate(typeof(node.law)) || return nothing
    return _check_masses(_with_parameters(node.law, values))
end

# The value, with the Jacobian stored for the reverse pass.
function _forward!(node::_Forward, values::Vector{Float64})
    fitted = node.fitted
    every = length(fitted) == length(values)
    out = Ref{Any}()
    # A fixed number has a derivative of zero in the pass, so that it compares
    # as a plain one does.
    function call(v)
        x = v
        if !every
            x = Vector{eltype(v)}(values)
            x[fitted] = v
        end
        result = _evaluate(node, x)
        out[] = result
        return result isa Real ? [result] : vec(result)
    end
    θ = every ? values : values[fitted]
    y, J = _value_and_columns(
        ReverseDiff.ForwardDiff, call, out, θ, _tied(node, values),
        _config(node, call, θ)
    )
    if !every
        full = zeros(size(J, 1), length(values))
        full[:, fitted] = J
        J = full
    end
    node.jacobian[] = J
    return y isa Real ? Float64(y) : map(Float64, y)
end

function _config(node::_Forward, call, θ)
    isassigned(node.config) && return node.config[]
    return node.config[] = ReverseDiff.ForwardDiff.JacobianConfig(call, θ)
end

# Whether a number of the law equals an argument, where one of the two has a
# derivative.
function _tied(node::_Forward, values)
    n = node.n
    args = _arguments(node, values)
    length(node.fitted) == length(values) &&
        return _among(view(values, 1:n), args)
    law_fitted = filter(<=(n), node.fitted)
    _among(view(values, law_fitted), args) && return true
    args_fitted = filter(>(n), node.fitted)
    isempty(args_fitted) && return false
    fixed = view(values, setdiff(1:n, law_fitted))
    return _among(fixed, view(values, args_fitted))
end

_leaves!(out, x::TrackedReal) = push!(out, x)
_leaves!(out, x::AbstractArray) = append!(out, x)

_current(x::TrackedReal) = (ReverseDiff.pull_value!(x); ReverseDiff.value(x))
_current(x) = (ReverseDiff.pull_value!(x); ReverseDiff.value(x))

# The values of the inputs as they are now, plain law parameters staying put.
function _input_values(node::_Forward, inputs, constants)
    values = Vector{Float64}(undef, length(constants))
    used = 0
    for (i, c) in enumerate(constants)
        if c === nothing
            values[i] = _current(inputs[used += 1])
        else
            values[i] = c
        end
    end
    return values
end

function _on_tape(f::F, dist, args...) where {F}
    params = _parameters(dist)
    slots = map(a -> a isa _TapedArg, args)
    inputs = Any[]
    constants = Union{Nothing, Float64}[]
    values = Float64[]
    fitted = Int[]
    function add(x)
        _is_fitted(x) && push!(fitted, length(values) + 1)
        if x isa TrackedReal
            push!(inputs, x)
            push!(constants, nothing)
            push!(values, ReverseDiff.value(x))
        else
            push!(constants, Float64(x))
            push!(values, Float64(x))
        end
        return nothing
    end
    foreach(add, params)
    # A replay rebuilds the law from new numbers. Rebuilding one that holds
    # tape numbers would record its constructor on a finished tape.
    plain = _with_parameters(dist, values)
    foreach(args, slots) do arg, taped
        taped || return nothing
        arg isa Real ? add(arg) : foreach(i -> add(arg[i]), eachindex(arg))
    end
    node = _Forward(
        f, plain, map(_value, args), slots, length(params), fitted,
        Ref{Matrix{Float64}}(), Ref{Any}()
    )
    value = _forward!(node, values)
    leaves = Tuple(inputs)
    tp = ReverseDiff.tape(leaves...)
    output = ReverseDiff.track(value, tp)
    ReverseDiff.record!(
        tp, ReverseDiff.SpecialInstruction, (node, constants), leaves, output
    )
    return output
end

@noinline function ReverseDiff.special_forward_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:Tuple{_Forward, Any}}
    )
    node, constants = instruction.func
    values = _input_values(node, instruction.input, constants)
    _check_replayed(node, values)
    ReverseDiff.value!(instruction.output, _forward!(node, values))
    return nothing
end

@noinline function ReverseDiff.special_reverse_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:Tuple{_Forward, Any}}
    )
    node, constants = instruction.func
    seed = ReverseDiff.deriv(instruction.output)
    s = seed isa Real ? [seed] : vec(seed)
    gradient = transpose(node.jacobian[]) * s
    used = 0
    for (i, c) in enumerate(constants)
        c === nothing || continue
        ReverseDiff._add_to_deriv!(instruction.input[used += 1], gradient[i])
    end
    ReverseDiff.unseed!(instruction.output)
    return nothing
end

# A function held out of differentiation, recorded as one node so that it is
# worked out again on each replay. It passes no derivative back.

# The tape objects in `x`, following fields and so captured values.
_tape_leaves!(out, x::Union{TrackedReal, TrackedArray}) = push!(out, x)
_tape_leaves!(out, x::AbstractArray{<:Union{AbstractFloat, Integer}}) = out
function _tape_leaves!(out, x::AbstractArray)
    foreach(i -> isassigned(x, i) && _tape_leaves!(out, x[i]), eachindex(x))
    return out
end
_tape_leaves!(out, x::Union{Type, Module, AbstractString, Symbol}) = out
function _tape_leaves!(out, x::T) where {T}
    for i in 1:fieldcount(T)
        isdefined(x, i) && _tape_leaves!(out, getfield(x, i))
    end
    return out
end

# `x` with each tape object replaced by its current value.
_values(x::Union{TrackedReal, TrackedArray}) = ReverseDiff.value(x)
_values(x::AbstractArray{<:Union{AbstractFloat, Integer}}) = x
_values(x::AbstractArray) = map(_values, x)
_values(x::Union{Tuple, NamedTuple}) = map(_values, x)
_values(x::Core.Box) = Core.Box(_values(x.contents))
_values(x::Union{Type, Module, AbstractString, Symbol}) = x
@generated function _values(x::T) where {T}
    fieldcount(T) == 0 && return :x
    fields = [:(_values(getfield(x, $i))) for i in 1:fieldcount(T)]
    return :(_rebuild(x, ($(fields...),)))
end

# `x` rebuilt around new field values, which change its type parameters.
function _rebuild(x::T, fields::Tuple) where {T}
    all(i -> fields[i] === getfield(x, i), eachindex(fields)) && return x
    R = T.name.wrapper{map(_value_type, T.parameters)...}
    return _new(R, fields)
end
@generated function _new(::Type{R}, fields::Tuple) where {R}
    n = fieldcount(R)
    # A field can keep an abstract type, as the `Vector{LogNormal}` of a
    # mixture's components does, which the new values must be converted to.
    values = [:(convert(fieldtype(R, $i), getfield(fields, $i))) for i in 1:n]
    return Expr(:new, R, values...)
end

_value_type(p) = p
function _value_type(::Type{T}) where {T}
    T <: TrackedReal && return ReverseDiff.valtype(T)
    T <: TrackedArray && return T.parameters[4]
    (T isa DataType && !isempty(T.parameters)) || return T
    return T.name.wrapper{map(_value_type, T.parameters)...}
end

# A result split into its floats, which a replay recomputes, and everything
# else, which is fixed in the tape.
function _split!(floats, fixed, x::AbstractFloat)
    push!(floats, x)
    return nothing
end
function _split!(floats, fixed, x::AbstractArray{<:AbstractFloat})
    append!(floats, x)
    return nothing
end
function _split!(floats, fixed, x::Union{Tuple, NamedTuple})
    foreach(v -> _split!(floats, fixed, v), x)
    return nothing
end
function _split!(floats, fixed, x)
    push!(fixed, x)
    return nothing
end

function _split(x)
    floats, fixed = Float64[], Any[]
    _split!(floats, fixed, x)
    return floats, fixed
end

# `template` with its floats taken in order from `values`.
_join(template::AbstractFloat, values, used) = values[used[] += 1]
function _join(template::AbstractArray{<:AbstractFloat}, values, used)
    first = used[] + 1
    used[] += length(template)
    return reshape(values[first:used[]], size(template))
end
function _join(template::Union{Tuple, NamedTuple}, values, used)
    return map(v -> _join(v, values, used), template)
end
_join(template, values, used) = template

# `f`, its arguments and the recording's result.
struct _Held{F, C, A, R}
    f::F
    accept::C
    args::A
    recorded::R
end

_held_value(f, args) = _values(f)(map(_values, args)...)

_shape(x::AbstractArray) = size(x)
_shape(x::Union{Tuple, NamedTuple}) = map(_shape, x)
_shape(x) = nothing

function _held_on_tape(f::F, accept::C, args::A) where {F, C, A}
    leaves = _tape_leaves!(Any[], (f, args))
    # A number indexed from a tracked array is only brought up to date when
    # asked.
    foreach(ReverseDiff.pull_value!, leaves)
    value = _held_value(f, args)
    value isa AbstractArray && (value = copy(value))
    taped = findfirst(ReverseDiff.hastape, leaves)
    # Nothing that can be replayed.
    isnothing(taped) && return value
    tp = ReverseDiff.tape(leaves[taped])
    floats, _ = _split(value)
    output = ReverseDiff.track(floats, tp)
    node = _Held(f, accept, args, value)
    ReverseDiff.record!(
        tp, ReverseDiff.SpecialInstruction, node, Tuple(leaves), output
    )
    return _join(value, output, Ref(0))
end

@noinline function ReverseDiff.special_forward_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Held}
    )
    foreach(ReverseDiff.pull_value!, instruction.input)
    node = instruction.func
    value = _held_value(node.f, node.args)
    floats, fixed = _split(value)
    _, recorded = _split(node.recorded)
    _shape(value) == _shape(node.recorded) || _changed(
        node, "the size", _shape(node.recorded), _shape(value)
    )
    for (old, new) in zip(recorded, fixed)
        node.accept(old, new) || _changed(node, "a result", old, new)
    end
    ReverseDiff.value!(instruction.output, floats)
    return nothing
end

@noinline function _changed(node, what, old, new)
    throw(
        ArgumentError(
            "$what of `nondifferentiable($(node.f))` changed from $old to " *
                "$new on a replayed ReverseDiff tape, which cannot follow " *
                "it. Record the tape again, or pass `accept` to " *
                "`nondifferentiable` if the recorded value still serves."
        )
    )
end

@noinline function ReverseDiff.special_reverse_exec!(
        instruction::ReverseDiff.SpecialInstruction{<:_Held}
    )
    ReverseDiff.unseed!(instruction.output)
    return nothing
end

# One method per non-trivial subset of tracked and untracked arguments, on the
# rules in `EpiAwareADToolsChainRulesCoreExt`.
for f in (
            :_gamma_cdf, :_gamma_logccdf, :_gamma_logcdf, :_beta_cdf,
            :_beta_logcdf, :_beta_logccdf,
        ),
        (A, B, C) in (
            (:TrackedReal, :TrackedReal, :TrackedReal),
            (:TrackedReal, :TrackedReal, :Real),
            (:TrackedReal, :Real, :TrackedReal),
            (:Real, :TrackedReal, :TrackedReal), (:TrackedReal, :Real, :Real),
            (:Real, :TrackedReal, :Real), (:Real, :Real, :TrackedReal),
        )

    @eval $f(a::$A, b::$B, x::$C) = track_rrule($f, a, b, x)
end

function _skellam_cdf(μ1::TrackedReal, μ2::TrackedReal, k::Integer)
    return track_rrule(_skellam_cdf, μ1, μ2, k)
end
function _skellam_cdf(μ1::TrackedReal, μ2::Real, k::Integer)
    return track_rrule(_skellam_cdf, μ1, μ2, k)
end
function _skellam_cdf(μ1::Real, μ2::TrackedReal, k::Integer)
    return track_rrule(_skellam_cdf, μ1, μ2, k)
end

# One rule call on the tape for the matrix functions, not the value-dependent
# loops inside them.
# A matrix written from parameters is a plain `Matrix` of tracked numbers, and
# is stacked into one tracked array so that it meets the same rule.
for f in (:matrix_exp, :matrix_expm1, :psd_sqrt)
    @eval $f(A::TrackedArray{<:Any, <:Any, 2}) = track_rrule($f, A)
    @eval function $f(A::AbstractMatrix{<:TrackedReal})
        isempty(A) && return zeros(Float64, size(A))
        return $f(reshape(vcat(vec(A)...), size(A)))
    end
end

# `E` and `logscale` come off the tape together, from one rule call.
function matrix_exp_scaled(A::TrackedArray{<:Any, <:Any, 2})
    y = track_rrule(_exp_scaled_packed, A)
    n = size(A, 1)
    return reshape(y[1:(n^2)], n, n), y[n^2 + 1]
end
function matrix_exp_scaled(A::AbstractMatrix{<:TrackedReal})
    return matrix_exp_scaled(reshape(vcat(vec(A)...), size(A)))
end

# Plain `truncated` of a `Gamma` with tracked parameters ends in a `MethodError`
# from StatsFuns, which does not say what to do.
function __init__()
    Base.Experimental.register_error_hint(MethodError) do io, exc, argtypes, _
        exc.f isa Function || return nothing
        nameof(exc.f) in (:_gammalogcdf, :_gammalogccdf) || return nothing
        any(T -> T <: TrackedReal, argtypes) || return nothing
        print(
            io, "\nFor a truncated law with parameters on a ReverseDiff \
            tape, use `truncated_ad_safe` in place of `truncated`."
        )
        return nothing
    end
    return nothing
end

end
