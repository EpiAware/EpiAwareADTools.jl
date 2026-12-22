module EpiAwareADToolsReverseDiffExt

import EpiAwareADTools: primal, track_rrule, primal_distribution,
    _primal_quantile, _replayed, _is_taped,
    _on_tape, _parameters, _with_parameters, _gamma_cdf, _gamma_logccdf,
    _beta_cdf, _skellam_cdf, _gamma_logcdf, _beta_logcdf, _beta_logccdf,
    matrix_exp, matrix_expm1, psd_sqrt
using ChainRulesCore: ChainRulesCore
using ReverseDiff: ReverseDiff, TrackedReal, TrackedArray
using Distributions: Distributions, Distribution, params, quantile

# Strip a ReverseDiff `TrackedReal` to its primal value. Reading `.value` off
# the tape entry does not record an operation, so a value stripped this way
# stays a constant — exactly the intended behaviour for a non-differentiable
# hyperparameter.
primal(x::TrackedReal) = primal(ReverseDiff.value(x))

_is_taped(::TrackedReal) = true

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

# A whole call as one node. The value and Jacobian come from one `ForwardDiff`
# pass over the law's parameters and the tracked arguments, on every replay.
# `law` and `args` are kept only for their shape; `slots` says which arguments
# take their values from the tape.
struct _Forward{F, D, A, S}
    f::F
    law::D
    args::A
    slots::S
    jacobian::Base.RefValue{Matrix{Float64}}
end

const _TapedArg = Union{
    TrackedReal, TrackedArray, AbstractArray{<:TrackedReal},
}

_value(x) = x
_value(x::Union{TrackedReal, TrackedArray}) = ReverseDiff.value(x)
_value(x::AbstractArray{<:TrackedReal}) = map(ReverseDiff.value, x)

# `_value` of each leaf: the law's parameters first, then each taped argument.
function _evaluate(node::_Forward, values)
    n = length(_parameters(node.law))
    used = Ref(n)
    args = map(node.args, node.slots) do arg, taped
        taped || return arg
        arg isa Real && return values[used[] += 1]
        first = used[] + 1
        used[] += length(arg)
        return reshape(values[first:used[]], size(arg))
    end
    return node.f(_with_parameters(node.law, values[1:n]), args...)
end

# The value, with the Jacobian stored for the reverse pass.
function _forward!(node::_Forward, values::Vector{Float64})
    out = Ref{Any}()
    function call(v)
        y = _evaluate(node, v)
        out[] = y
        return y isa Real ? [y] : vec(y)
    end
    node.jacobian[] = ReverseDiff.ForwardDiff.jacobian(call, values)
    y = out[]
    primal_of(d) = Float64(ReverseDiff.ForwardDiff.value(d))
    return y isa Real ? primal_of(y) : map(primal_of, y)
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
    function add(x)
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
    foreach(args, slots) do arg, taped
        taped || return nothing
        arg isa Real ? add(arg) : foreach(i -> add(arg[i]), eachindex(arg))
    end
    node = _Forward(
        f, dist, map(_value, args), slots, Ref{Matrix{Float64}}()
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
matrix_exp(A::TrackedArray) = track_rrule(matrix_exp, A)
matrix_expm1(A::TrackedArray) = track_rrule(matrix_expm1, A)
psd_sqrt(Σ::TrackedArray) = track_rrule(psd_sqrt, Σ)

end
