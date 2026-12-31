module EpiAwareADToolsEnzymeForwardDiffExt

using EpiAwareADTools: EpiAwareADTools, _ruled, _fields, _from_fields,
    Constant, _unwrap, _value_and_columns, _among, _floats,
    _number_arguments, _value_and_gradient, _refuse_duals
using Enzyme: Enzyme, Active, Annotation, Const, Duplicated
using Enzyme.EnzymeRules: EnzymeRules, AugmentedReturn, RevConfig
using ForwardDiff: ForwardDiff

# The inputs the rule differentiates, in order: the law's parameters, then each
# argument that is not constant.
_inputs(dist::Const) = Float64[]
_inputs(dist::Active) = _fields(dist.val)
_extra(a::Const) = ()
_extra(a::Active{<:Real}) = (a.val,)
_extra(a::Duplicated{<:AbstractArray{<:Real}}) = a.val
_extra(a::Duplicated{<:Constant}) = ()
_extra(a::Active{<:Constant}) = ()

# Rebuild the law and arguments from the values of the inputs.
function _rebuild(values, dist::Annotation, args::Tuple)
    n = length(_inputs(dist))
    law = dist isa Const ? dist.val : _from_fields(dist.val, values[1:n])
    return law, _rebuild_args(values, n, args...)
end
_rebuild_args(values, used) = ()
function _rebuild_args(values, used, a::Const, rest...)
    return (_unwrap(a.val), _rebuild_args(values, used, rest...)...)
end
function _rebuild_args(
        values, used, a::Union{Duplicated{<:Constant}, Active{<:Constant}},
        rest...
    )
    return (a.val.value, _rebuild_args(values, used, rest...)...)
end
function _rebuild_args(values, used, a::Active{<:Real}, rest...)
    return (values[used + 1], _rebuild_args(values, used + 1, rest...)...)
end
function _rebuild_args(values, used, a::Duplicated{<:AbstractArray}, rest...)
    n = length(a.val)
    x = reshape(values[(used + 1):(used + n)], size(a.val))
    return (x, _rebuild_args(values, used + n, rest...)...)
end

# `f` and its Jacobian in the inputs, from one pass.
function _value_and_jacobian(f::F, dist::Annotation, args::A) where {F, A}
    R = Base.promote_op(
        f, typeof(dist.val), map(a -> typeof(_unwrap(a.val)), args)...
    )
    θ = _inputs(dist)
    foreach(a -> append!(θ, _extra(a)), args)
    out = Ref{Any}()
    function call(v)
        law, vals = _rebuild(v, dist, args)
        y = f(law, vals...)
        out[] = y
        return y isa Real ? [y] : vec(y)
    end
    tied = _among(
        view(θ, 1:length(_inputs(dist))), last(_rebuild(θ, dist, args))
    )
    y, J = _value_and_columns(ForwardDiff, call, out, θ, tied)
    return y::R, J
end

# An argument as `f` receives it, marked when it carries no derivative.
_argument(a::Const) = Constant(_unwrap(a.val))
_argument(a::Annotation) = a.val

# Whether the typed route takes the call, which the types alone decide.
function _typed(f, dist, args::Tuple)
    vals = map(_argument, args)
    R = Base.promote_op(f, typeof(dist.val), map(typeof ∘ _unwrap, vals)...)
    return R <: Base.IEEEFloat && _number_arguments(vals)
end

function EnzymeRules.augmented_primal(
        config::RevConfig, ::Const{typeof(_ruled)}, ::Type{RT}, f::Const,
        dist::Union{Const, Active}, args::Vararg{Annotation, N}
    ) where {RT, N}
    _refuse_duals(Tuple{typeof(dist.val), map(a -> typeof(a.val), args)...})
    value, J = if _typed(f.val, dist, args)
        law = dist isa Const ? nothing : dist.val
        _value_and_gradient(
            f.val, law, dist.val, map(_argument, args)
        )
    else
        _value_and_jacobian(f.val, dist, args)
    end
    primal = EnzymeRules.needs_primal(config) ? value : nothing
    shadow = EnzymeRules.needs_shadow(config) ? Enzyme.make_zero(value) :
        nothing
    tape = (J, shadow)
    R = EnzymeRules.augmented_rule_return_type(config, RT, tape)
    return R(primal, shadow, tape)
end

# The cotangents of the law and arguments from that of the inputs, `g`. Array
# cotangents are added to their shadows. With runtime activity `rt`, a constant
# array is its own shadow and is left alone.
function _pull_back(g, rt, dist::Annotation, args::Tuple)
    n = length(_inputs(dist))
    law = dist isa Const ? nothing :
        _from_fields(dist.val, g[1:n])::typeof(dist.val)
    return (law, _pull_args(g, rt, n, args...)...)
end
_pull_args(g, rt, used) = ()
function _pull_args(g, rt, used, ::Const, rest...)
    return (nothing, _pull_args(g, rt, used, rest...)...)
end
function _pull_args(g, rt, used, a::Active{T}, rest...) where {T <: Real}
    return (T(g[used + 1]), _pull_args(g, rt, used + 1, rest...)...)
end
function _pull_args(g, rt, used, ::Duplicated{<:Constant}, rest...)
    return (nothing, _pull_args(g, rt, used, rest...)...)
end
function _pull_args(g, rt, used, a::Active{<:Constant}, rest...)
    return (Enzyme.make_zero(a.val), _pull_args(g, rt, used, rest...)...)
end
function _pull_args(g, rt, used, a::Duplicated{<:AbstractArray}, rest...)
    n = length(a.val)
    if !(rt && a.dval === a.val)
        a.dval .+= reshape(g[(used + 1):(used + n)], size(a.val))
    end
    return (nothing, _pull_args(g, rt, used + n, rest...)...)
end

# `dret` holds a scalar result's cotangent. A vector result's has accumulated
# in the shadow.
function EnzymeRules.reverse(
        config::RevConfig, ::Const{typeof(_ruled)}, dret, tape, f::Const,
        dist::Union{Const, Active}, args::Vararg{Annotation, N}
    ) where {N}
    J, shadow = tape
    rt = EnzymeRules.runtime_activity(config)
    if J isa Tuple
        g = map(Base.Fix2(*, dret.val), J)
        n = dist isa Const ? 0 : length(_floats(dist.val))
        law = dist isa Const ? nothing :
            _from_fields(dist.val, g)::typeof(dist.val)
        return (nothing, law, _pull_args(g, rt, n, args...)...)
    end
    if dret isa Active
        g = vec(J) .* dret.val
    elseif shadow === nothing
        g = zeros(size(J, 2))
    else
        g = transpose(J) * vec(shadow)
        fill!(shadow, 0)
    end
    return (nothing, _pull_back(g, rt, dist, args)...)
end

end
