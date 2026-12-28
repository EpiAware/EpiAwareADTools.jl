module EpiAwareADToolsMooncakeForwardDiffExt

using Distributions: Distribution
using EpiAwareADTools: _ruled, _fields, _from_fields, Constant, _unwrap,
    _value_and_columns, _among, _fill_args, _number_arguments,
    _value_and_gradient, _floats, _refuse_duals
using ForwardDiff: ForwardDiff
using Mooncake: Mooncake, CoDual, NoRData, NoTangent

# Mooncake differentiates every float and does not say which arguments are
# constant. The rule therefore takes scalars, which are cheap to include, and
# integer data. A float array in the arguments matches no rule, so Mooncake
# differentiates `f` itself.
const _Scalar = Union{Base.IEEEFloat, Integer}
const _Arg = Union{_Scalar, Nothing, AbstractArray{<:Integer}, Constant}

_extra(a::AbstractFloat) = (a,)
_extra(a) = ()

_arg_rdata(g, used) = ()
function _arg_rdata(g, used, a::T, rest...) where {T <: AbstractFloat}
    return (T(g[used + 1]), _arg_rdata(g, used + 1, rest...)...)
end
function _arg_rdata(g, used, a, rest...)
    return (NoRData(), _arg_rdata(g, used, rest...)...)
end
function _arg_rdata(g, used, a::Constant, rest...)
    zeroed = Mooncake.zero_rdata(a)
    return (zeroed, _arg_rdata(g, used, rest...)...)
end

# The law's cotangent as a Mooncake tangent, field by field.
_tangent(x::AbstractFloat) = x
_tangent(::Union{Integer, Nothing}) = NoTangent()
_tangent(x::Tuple) = map(_tangent, x)
function _tangent(x::T) where {T}
    names = fieldnames(T)
    isempty(names) && return NoTangent()
    fields = NamedTuple{names}(map(n -> _tangent(getfield(x, n)), names))
    return Mooncake.Tangent(fields)
end

function _typed_rule(f::F, law::D, vals::A) where {F, D, A}
    value, J = _value_and_gradient(f, law, law, vals)
    n = length(_floats(law))
    function forward_differentiated_pullback(dy)
        g = map(Base.Fix2(*, dy), J)
        cotangent = _from_fields(law, g)::D
        return (
            NoRData(), NoRData(), Mooncake.rdata(_tangent(cotangent)),
            _arg_rdata(g, n, vals...)...,
        )
    end
    return Mooncake.zero_fcodual(value), forward_differentiated_pullback
end

Mooncake.@is_primitive(
    Mooncake.DefaultCtx, Mooncake.ReverseMode,
    Tuple{typeof(_ruled), Function, Distribution, Vararg{_Arg}}
)

# `f` and its Jacobian in the law's parameters and float arguments, from one
# pass.
function _value_and_jacobian(f::F, dist::D, args::A) where {F, D, A}
    θ = _fields(dist)
    n = length(θ)
    foreach(a -> append!(θ, _extra(a)), args)
    out = Ref{Any}()
    function call(v)
        law = _from_fields(dist, v[1:n])
        y = f(law, _fill_args(v, n, args...)...)
        out[] = y
        return y isa Real ? [y] : vec(y)
    end
    tied = _among(view(θ, 1:n), map(_unwrap, args))
    y, J = _value_and_columns(ForwardDiff, call, out, θ, tied)
    R = Base.promote_op(f, D, map(a -> typeof(_unwrap(a)), args)...)
    return y::R, J, n
end

function Mooncake.rrule!!(
        ::CoDual{typeof(_ruled)}, f::CoDual, dist::CoDual,
        args::Vararg{CoDual, N}
    ) where {N}
    law = Mooncake.primal(dist)
    vals = map(Mooncake.primal, args)
    _refuse_duals(Tuple{typeof(law), map(typeof, vals)...})
    fn = Mooncake.primal(f)
    R = Base.promote_op(fn, typeof(law), map(typeof ∘ _unwrap, vals)...)
    R <: Base.IEEEFloat && _number_arguments(vals) &&
        return _typed_rule(fn, law, vals)
    value, J, n = _value_and_jacobian(fn, law, vals)
    # A vector result's cotangent accumulates in its fdata; a scalar's comes
    # in as the pullback's argument.
    out = Mooncake.zero_fcodual(value)
    dout = Mooncake.tangent(out)
    function forward_differentiated_pullback(dy)
        g = value isa Real ? vec(J) .* dy : transpose(J) * vec(dout)
        cotangent = _from_fields(law, g[1:n])::typeof(law)
        return (
            NoRData(), NoRData(), Mooncake.rdata(_tangent(cotangent)),
            _arg_rdata(g, n, vals...)...,
        )
    end
    return out, forward_differentiated_pullback
end

end
