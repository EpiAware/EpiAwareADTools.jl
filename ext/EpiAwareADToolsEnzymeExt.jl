module EpiAwareADToolsEnzymeExt

using EpiAwareADTools: primal, _gamma_cdf, _gamma_cdf_value_and_partials,
    _gamma_logccdf, _gamma_logccdf_value_and_partials,
    _gamma_logcdf, _gamma_logcdf_value_and_partials,
    _beta_logcdf, _beta_logcdf_value_and_partials,
    _beta_logccdf, _beta_logccdf_value_and_partials,
    _beta_cdf, _beta_cdf_value_and_partials,
    _skellam_cdf, _skellam_cdf_value_and_partials,
    _NonDifferentiable, matrix_exp, matrix_expm1, matrix_exp_frechet
using EpiAwareADTools: EpiAwareADTools
using Enzyme: Enzyme, BatchDuplicated, Const, Duplicated
using Enzyme.EnzymeRules: EnzymeRules, AugmentedReturn, FwdConfig,
    RevConfigWidth, needs_primal, needs_shadow
using LinearAlgebra: dot
using LogExpFunctions: xlog1py
using SpecialFunctions: gamma, gamma_inc, digamma

# `primal` is a tape-strip returning a non-differentiable primal value, so it is
# marked `EnzymeRules.inactive`: Enzyme runs the primal unchanged and treats the
# result as a constant, contributing no tangent / no cotangent in either mode.
# `inactive` covers every activity / batch-width / mode permutation uniformly.
# Other backends get the same treatment via the ChainRules `@non_differentiable
# primal` mark, the ForwardDiff/ReverseDiff primal-stripping methods, and the
# Mooncake `@zero_derivative` rule.
EnzymeRules.inactive(::typeof(primal), args...) = nothing

# `_NonDifferentiable`: the same `inactive` marking for any instance of the
# wrapper type, whatever the wrapped function, closures included. Enzyme
# treats the whole call as a constant in every mode, which also zeroes a
# captured value's contribution (see `nondifferentiable`'s docstring).
EnzymeRules.inactive(::_NonDifferentiable, args...) = nothing

# The Gamma and Beta rules take plain numbers only. A rule that took any `Real`
# would take a dual number too, and Enzyme reverse over ForwardDiff would then
# give a zero second derivative with no error.
const _Plain = Union{Integer, AbstractFloat}

# `EnzymeRules.@easy_rule` expands into both the reverse-mode
# (`augmented_primal` / `reverse`) and forward-mode (`forward`) rules for
# `_gamma_cdf`. The analytical (dk, dθ, dx) come from
# `_gamma_cdf_value_and_partials` in `src/gamma_ad.jl`, the single
# source-of-truth helper shared with the ChainRules rrule and the ForwardDiff
# Dual path. Routing `_gamma_cdf` through this rule avoids Enzyme
# differentiating `SpecialFunctions.gamma_inc` directly.
EnzymeRules.@easy_rule(
    _gamma_cdf(k::_Plain, θ::_Plain, x::_Plain),
    @setup(
        _vp = _gamma_cdf_value_and_partials(k, θ, x),
        dk = _vp[2],
        dθ = _vp[3],
        dx = _vp[4],
    ),
    (dk, dθ, dx)
)

# `EnzymeRules.@easy_rule` for `_gamma_logccdf`, the `_gamma_cdf` rule's
# log-space survival counterpart. The analytical (dk, dθ, dx) come from
# `_gamma_logccdf_value_and_partials` in `src/gamma_ad.jl`, the same
# source-of-truth helper the ChainRules rrule and the ForwardDiff Dual path
# use.
EnzymeRules.@easy_rule(
    _gamma_logccdf(k::_Plain, θ::_Plain, x::_Plain),
    @setup(
        _vp = _gamma_logccdf_value_and_partials(k, θ, x),
        dk = _vp[2],
        dθ = _vp[3],
        dx = _vp[4],
    ),
    (dk, dθ, dx)
)

include("enzyme_upstream_rules.jl")

# `EnzymeRules.@easy_rule` for the log-space CDFs `_gamma_logcdf`,
# `_beta_logcdf` and `_beta_logccdf`, with the partials from the matching
# `_value_and_partials` helpers in `src/log_cdf_ad.jl`.
EnzymeRules.@easy_rule(
    _gamma_logcdf(k::_Plain, θ::_Plain, x::_Plain),
    @setup(
        _vp = _gamma_logcdf_value_and_partials(k, θ, x),
        dk = _vp[2],
        dθ = _vp[3],
        dx = _vp[4],
    ),
    (dk, dθ, dx)
)
EnzymeRules.@easy_rule(
    _beta_logcdf(α::_Plain, β::_Plain, x::_Plain),
    @setup(
        _vp = _beta_logcdf_value_and_partials(α, β, x),
        dα = _vp[2],
        dβ = _vp[3],
        dx = _vp[4],
    ),
    (dα, dβ, dx)
)
EnzymeRules.@easy_rule(
    _beta_logccdf(α::_Plain, β::_Plain, x::_Plain),
    @setup(
        _vp = _beta_logccdf_value_and_partials(α, β, x),
        dα = _vp[2],
        dβ = _vp[3],
        dx = _vp[4],
    ),
    (dα, dβ, dx)
)

# `EnzymeRules.@easy_rule` for `_beta_cdf`, the `_gamma_cdf` rule's
# counterpart. The analytical (dα, dβ, dx) come from
# `_beta_cdf_value_and_partials` in `src/beta_ad.jl`, the same
# source-of-truth helper the ChainRules rrule and the ForwardDiff Dual path
# use. Routing `_beta_cdf` through this rule avoids Enzyme differentiating
# `SpecialFunctions.beta_inc` directly, and, since Enzyme never traces into
# the helper, the `gamma(x)` mis-lowering noted above cannot affect the
# `pdf(Beta(...))` call it makes for `dx` either.
EnzymeRules.@easy_rule(
    _beta_cdf(α::_Plain, β::_Plain, x::_Plain),
    @setup(
        _vp = _beta_cdf_value_and_partials(α, β, x),
        dα = _vp[2],
        dβ = _vp[3],
        dx = _vp[4],
    ),
    (dα, dβ, dx)
)

# `EnzymeRules.@easy_rule` for `_skellam_cdf(μ1, μ2, k)`. Avoiding Enzyme's
# direct traversal of `nchisqcdf`'s Rmath foreigncall keeps `cdf_ad_safe` /
# `logcdf_ad_safe` / `ccdf_ad_safe` / `logccdf_ad_safe` on `Skellam`
# differentiable in both rates.
EnzymeRules.@easy_rule(
    _skellam_cdf(μ1::_Plain, μ2::_Plain, k::Integer),
    @setup(
        _vp = _skellam_cdf_value_and_partials(μ1, μ2, k),
        dμ1 = _vp[2],
        dμ2 = _vp[3],
    ),
    (dμ1, dμ2, 0)
)

# Keep the `T <: Real` bound: `Union{Missing, Any}` collapses to `Any`, so a
# wider signature would match `deepcopy(::Vector{Any})` and silently zero a
# real tangent.
function EnzymeRules.inactive(
        ::typeof(deepcopy),
        ::AbstractArray{Union{Missing, T}}
    ) where {T <: Real}
    return nothing
end

# Forward-mode rule for `LinearAlgebra.dot`, which BLAS leaves without a
# derivative. Runtime activity flags an inactive argument by aliasing its
# shadow to its primal, so aliasing arguments must be treated as `Const`.
function _rt_const(config, x)
    x isa Enzyme.Const && return true
    return EnzymeRules.runtime_activity(config) && x.dval === x.val
end
function _rt_const(config, x, i::Int)
    x isa Enzyme.Const && return true
    return EnzymeRules.runtime_activity(config) && x.dval[i] === x.val
end

# Un-batched: both `x` and `y` are `Const` or plain `Duplicated`.
function EnzymeRules.forward(
        config::EnzymeRules.FwdConfig,
        func::Enzyme.Const{typeof(dot)},
        RT::Type{
            <:Union{
                Enzyme.Const, Enzyme.DuplicatedNoNeed,
                Enzyme.Duplicated,
            },
        },
        x::Union{
            Enzyme.Const{<:AbstractArray{<:Real}},
            Enzyme.Duplicated{<:AbstractArray{<:Real}},
        },
        y::Union{
            Enzyme.Const{<:AbstractArray{<:Real}},
            Enzyme.Duplicated{<:AbstractArray{<:Real}},
        }
    )
    dres = zero(promote_type(eltype(x.val), eltype(y.val)))
    _rt_const(config, x) || (dres += dot(x.dval, y.val))
    _rt_const(config, y) || (dres += dot(x.val, y.dval))
    if EnzymeRules.needs_primal(config) && EnzymeRules.needs_shadow(config)
        return Enzyme.Duplicated(func.val(x.val, y.val), dres)
    elseif EnzymeRules.needs_primal(config)
        return func.val(x.val, y.val)
    elseif EnzymeRules.needs_shadow(config)
        return dres
    else
        return nothing
    end
end

# Batched: DifferentiationInterface seeds every direction in one pass.
const _DotBatchArg = Union{
    Enzyme.Const{<:AbstractArray{<:Real}},
    Enzyme.BatchDuplicated{<:AbstractArray{<:Real}},
}

function EnzymeRules.forward(
        config::EnzymeRules.FwdConfig,
        func::Enzyme.Const{typeof(dot)},
        RT::Type{<:Union{Enzyme.BatchDuplicatedNoNeed, Enzyme.BatchDuplicated}},
        x::_DotBatchArg,
        y::_DotBatchArg
    )
    N = EnzymeRules.width(config)
    T = promote_type(eltype(x.val), eltype(y.val))
    dvals = ntuple(Val(N)) do i
        dres = zero(T)
        _rt_const(config, x, i) || (dres += dot(x.dval[i], y.val))
        _rt_const(config, y, i) || (dres += dot(x.val, y.dval[i]))
        dres
    end
    if EnzymeRules.needs_primal(config) && EnzymeRules.needs_shadow(config)
        return Enzyme.BatchDuplicated(func.val(x.val, y.val), dvals)
    elseif EnzymeRules.needs_primal(config)
        return func.val(x.val, y.val)
    elseif EnzymeRules.needs_shadow(config)
        return dvals
    else
        return nothing
    end
end

# Batched arguments with a discarded result: the return type is `Const`. At
# least one argument is `BatchDuplicated`, so these do not overlap the
# un-batched rule, which takes the all-`Const` case.
function EnzymeRules.forward(
        config::EnzymeRules.FwdConfig,
        func::Enzyme.Const{typeof(dot)},
        ::Type{<:Enzyme.Const},
        x::Enzyme.BatchDuplicated{<:AbstractArray{<:Real}},
        y::_DotBatchArg
    )
    return EnzymeRules.needs_primal(config) ? func.val(x.val, y.val) : nothing
end
function EnzymeRules.forward(
        config::EnzymeRules.FwdConfig,
        func::Enzyme.Const{typeof(dot)},
        ::Type{<:Enzyme.Const},
        x::Enzyme.Const{<:AbstractArray{<:Real}},
        y::Enzyme.BatchDuplicated{<:AbstractArray{<:Real}}
    )
    return EnzymeRules.needs_primal(config) ? func.val(x.val, y.val) : nothing
end

# `Base.range_start_step_length`, which builds a float range from a start and a
# step: a float times or divided into an integer range goes through it. Base
# rounds both to fractions there, so Enzyme's own derivative is zero with no
# error. The tangent is the range of the tangents, laid out as the primal is.
# Remove once Enzyme differentiates this function itself.
#
# Precompilation fails if an extension overwrites a method. The length of each
# range rule is narrowed to a union with a type of this module, which no rule
# of Enzyme's can name, so a fix there never breaks loading.
struct _NoLength <: Integer end
const _Length = Const{<:Union{Base.BitInteger, _NoLength}}

function _range_tangent(r::StepRangeLen{T, R, S}, da, dstep) where {T, R, S}
    ref = R(da + (r.offset - 1) * dstep)
    return typeof(r)(ref, S(dstep), r.len, r.offset)
end

_dval(x::Const, i) = zero(x.val)
_dval(x::Duplicated, i) = x.dval
_dval(x::BatchDuplicated, i) = x.dval[i]

function EnzymeRules.forward(
        config::FwdConfig, func::Const{typeof(Base.range_start_step_length)},
        ::Type{<:Enzyme.Annotation}, a::Enzyme.Annotation{T},
        step::Enzyme.Annotation{T}, len::_Length
    ) where {T <: Base.IEEEFloat}
    r = func.val(a.val, step.val, len.val)
    needs_shadow(config) || return needs_primal(config) ? r : nothing
    shadows = ntuple(Val(EnzymeRules.width(config))) do i
        _range_tangent(r, _dval(a, i), _dval(step, i))
    end
    if EnzymeRules.width(config) == 1
        return needs_primal(config) ? Duplicated(r, shadows[1]) : shadows[1]
    end
    return needs_primal(config) ? BatchDuplicated(r, shadows) : shadows
end

function EnzymeRules.augmented_primal(
        config::EnzymeRules.RevConfig,
        func::Const{typeof(Base.range_start_step_length)}, ::Type{RT},
        a::Enzyme.Annotation{T}, step::Enzyme.Annotation{T},
        len::_Length
    ) where {RT, T <: Base.IEEEFloat}
    r = func.val(a.val, step.val, len.val)
    primal = needs_primal(config) ? r : nothing
    shadow = needs_shadow(config) ? Enzyme.make_zero(r) : nothing
    return AugmentedReturn(primal, shadow, r.offset)
end

# The cotangent of the range in direction `i`. Several directions at once arrive
# as a tuple, and none when the range is unused.
_cotangent_in(dret::Enzyme.Active, i) = dret.val
_cotangent_in(dret::Tuple, i) = dret[i].val
_cotangent_in(dret::Type, i) = nothing
_range_pullback(::Type{T}, ::Nothing, offset) where {T} = (zero(T), zero(T))

# The cotangents of the start and step from that of the range, whose elements
# are `ref + (i - offset) * step`.
# The cotangent of a double-width number lands on both its parts, and the high
# one holds it, as in Enzyme's rules for float ranges.
function _range_pullback(::Type{T}, g, offset) where {T}
    ref, step = _high(g.ref), _high(g.step)
    return (T(ref), T(step + (offset - 1) * ref))
end
_high(x::Base.TwicePrecision) = x.hi
_high(x) = x

function EnzymeRules.reverse(
        config::EnzymeRules.RevConfig,
        ::Const{typeof(Base.range_start_step_length)}, dret, offset,
        a::Enzyme.Annotation{T}, step::Enzyme.Annotation{T},
        len::_Length
    ) where {T <: Base.IEEEFloat}
    N = EnzymeRules.width(config)
    grads = ntuple(Val(N)) do i
        _range_pullback(T, _cotangent_in(dret, i), offset)
    end
    return (
        _cotangent(a, map(first, grads)), _cotangent(step, map(last, grads)),
        nothing,
    )
end

# A rule's return for one argument, from the cotangent of each direction.
_cotangent(::Const, grads::Tuple) = nothing
_cotangent(::Enzyme.Annotation, grads::Tuple{Any}) = only(grads)
_cotangent(::Enzyme.Annotation, grads::Tuple) = grads
_cotangent(::Const, grads::Tuple{Any}) = nothing

# `Base.range_start_stop_length`, behind `range(start, stop; length)`. Enzyme
# has its own rules, which negate the start's derivative in forward mode and
# take the range to hold its start first, which one crossing zero does not.
# These are narrower, in the length being constant, so they take its place.
# Remove them once Enzyme's rules agree with ForwardDiff: until then a fix
# there is shadowed by these.
function EnzymeRules.forward(
        config::FwdConfig, func::Const{typeof(Base.range_start_stop_length)},
        ::Type{<:Enzyme.Annotation}, start::Enzyme.Annotation{T},
        stop::Enzyme.Annotation{T}, len::_Length
    ) where {T <: Base.IEEEFloat}
    r = func.val(start.val, stop.val, len.val)
    needs_shadow(config) || return needs_primal(config) ? r : nothing
    shadows = ntuple(Val(EnzymeRules.width(config))) do i
        da, db = _dval(start, i), _dval(stop, i)
        _range_tangent(r, da, (db - da) / max(len.val - 1, 1))
    end
    if EnzymeRules.width(config) == 1
        return needs_primal(config) ? Duplicated(r, shadows[1]) : shadows[1]
    end
    return needs_primal(config) ? BatchDuplicated(r, shadows) : shadows
end

function EnzymeRules.augmented_primal(
        config::EnzymeRules.RevConfig,
        func::Const{typeof(Base.range_start_stop_length)}, ::Type{RT},
        start::Enzyme.Annotation{T}, stop::Enzyme.Annotation{T},
        len::_Length
    ) where {RT, T <: Base.IEEEFloat}
    r = func.val(start.val, stop.val, len.val)
    primal = needs_primal(config) ? r : nothing
    shadow = needs_shadow(config) ? Enzyme.make_zero(r) : nothing
    return AugmentedReturn(primal, shadow, r.offset)
end

function EnzymeRules.reverse(
        config::EnzymeRules.RevConfig,
        ::Const{typeof(Base.range_start_stop_length)}, dret, offset,
        start::Enzyme.Annotation{T}, stop::Enzyme.Annotation{T},
        len::_Length
    ) where {T <: Base.IEEEFloat}
    N = EnzymeRules.width(config)
    grads = ntuple(Val(N)) do i
        a, step = _range_pullback(T, _cotangent_in(dret, i), offset)
        db = len.val > 1 ? step / (len.val - 1) : zero(T)
        return (a - db, db)
    end
    return (
        _cotangent(start, map(first, grads)),
        _cotangent(stop, map(last, grads)), nothing,
    )
end

# Matrix exponential rules, so Enzyme calls the Frechet derivative and does not
# differentiate the scaling-and-squaring loop. `matrix_expm1` has the same
# derivative as `matrix_exp`.
#
# Forward mode: Enzyme differentiates the `matrix_exp` loop directly, two to
# three times faster than the Frechet derivative, whose block matrix is twice
# the size. `matrix_expm1` needs a rule because its loop raises a runtime
# activity error under strict forward mode. The rules cover single and batched
# directions.
function EnzymeRules.forward(
        config::FwdConfig, ::Const{typeof(matrix_expm1)},
        ::Type{<:Duplicated}, A::Duplicated
    )
    Y = matrix_expm1(A.val)
    dY = _rt_const(config, A) ? zero(Y) : matrix_exp_frechet(A.val, A.dval)
    needs_primal(config) && needs_shadow(config) &&
        return Duplicated(Y, dY)
    needs_shadow(config) && return dY
    needs_primal(config) && return Y
    return nothing
end

function EnzymeRules.forward(
        config::FwdConfig, ::Const{typeof(matrix_expm1)},
        ::Type{<:BatchDuplicated}, A::BatchDuplicated
    )
    Y = matrix_expm1(A.val)
    dY = ntuple(Val(EnzymeRules.width(config))) do i
        _rt_const(config, A, i) && return zero(Y)
        return matrix_exp_frechet(A.val, A.dval[i])
    end
    needs_primal(config) && needs_shadow(config) &&
        return BatchDuplicated(Y, dY)
    needs_shadow(config) && return dY
    needs_primal(config) && return Y
    return nothing
end

# Reverse mode, width one, for both functions.
for f in (:matrix_exp, :matrix_expm1)
    @eval begin
        function EnzymeRules.augmented_primal(
                config::RevConfigWidth{1}, ::Const{typeof($f)},
                ::Type{<:Duplicated}, A::Duplicated
            )
            Y = $f(A.val)
            shadow = needs_shadow(config) ? zero(Y) : nothing
            out = needs_primal(config) ? Y : nothing
            return AugmentedReturn(out, shadow, (copy(A.val), shadow))
        end

        function EnzymeRules.reverse(
                config::RevConfigWidth{1}, ::Const{typeof($f)},
                ::Type{<:Duplicated}, tape, A::Duplicated
            )
            Aval, Ybar = tape
            isnothing(Ybar) && return (nothing,)
            _rt_const(config, A) ||
                (A.dval .+= matrix_exp_frechet(Aval', Ybar))
            fill!(Ybar, zero(eltype(Ybar)))
            return (nothing,)
        end
    end
end

# The named exception to strict Enzyme for DynamicPPL model evaluation; the
# reason is in the docstring of `dynamicppl_runtime_activity`.
function EpiAwareADTools.dynamicppl_runtime_activity(mode::Enzyme.Mode)
    return Enzyme.set_runtime_activity(mode)
end

end
