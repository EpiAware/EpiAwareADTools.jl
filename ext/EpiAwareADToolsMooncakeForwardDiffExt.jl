module EpiAwareADToolsMooncakeForwardDiffExt

using Distributions: Distribution
using EpiAwareADTools: _ruled, _fields, _from_fields, Constant, _unwrap
using ForwardDiff: ForwardDiff
using Mooncake: Mooncake, CoDual, NoRData, NoTangent

# Mooncake differentiates every float and does not say which arguments are
# constant. The rule therefore takes scalars, which are cheap to include, and
# integer data. A float array in the arguments matches no rule, so Mooncake
# differentiates `f` itself.
const _Scalar = Union{Base.IEEEFloat, Integer}
const _Arg = Union{_Scalar, Nothing, AbstractArray{<:Integer}, Constant}

_strip(y::Real) = ForwardDiff.value(y)
_strip(y::AbstractArray) = map(ForwardDiff.value, y)

_extra(a::AbstractFloat) = (a,)
_extra(a) = ()

_rebuild_args(values, used) = ()
function _rebuild_args(values, used, a::AbstractFloat, rest...)
    return (values[used + 1], _rebuild_args(values, used + 1, rest...)...)
end
function _rebuild_args(values, used, a, rest...)
    return (_unwrap(a), _rebuild_args(values, used, rest...)...)
end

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
        y = f(law, _rebuild_args(v, n, args...)...)
        out[] = y
        return y isa Real ? [y] : vec(y)
    end
    J = ForwardDiff.jacobian(call, θ)::Matrix{Float64}
    R = Base.promote_op(f, D, map(a -> typeof(_unwrap(a)), args)...)
    return _strip(out[])::R, J, n
end

function Mooncake.rrule!!(
        ::CoDual{typeof(_ruled)}, f::CoDual, dist::CoDual,
        args::Vararg{CoDual, N}
    ) where {N}
    law = Mooncake.primal(dist)
    vals = map(Mooncake.primal, args)
    value, J, n = _value_and_jacobian(Mooncake.primal(f), law, vals)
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
