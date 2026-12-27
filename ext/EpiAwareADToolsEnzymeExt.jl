module EpiAwareADToolsEnzymeExt

using EpiAwareADTools: primal, _skellam_cdf, _skellam_cdf_value_and_partials,
    _NonDifferentiable, matrix_exp, matrix_expm1, matrix_exp_frechet
using EpiAwareADTools: EpiAwareADTools
using Enzyme: Enzyme, BatchDuplicated, Const, Duplicated
using Enzyme.EnzymeRules: EnzymeRules, AugmentedReturn, FwdConfig,
    RevConfigWidth, needs_primal, needs_shadow
using LinearAlgebra: dot
using Distributions: Gamma, pdf
using LogExpFunctions: xlog1py
using EpiAwareADTools: MeasureBase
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

include("enzyme_upstream_rules.jl")

# `EnzymeRules.@easy_rule` for `_skellam_cdf(μ1, μ2, k)`. Avoiding Enzyme's
# direct traversal of `nchisqcdf`'s Rmath foreigncall keeps `cdf_ad_safe` /
# `logcdf_ad_safe` / `ccdf_ad_safe` / `logccdf_ad_safe` on `Skellam`
# differentiable in both rates.
EnzymeRules.@easy_rule(
    _skellam_cdf(μ1::Real, μ2::Real, k::Integer),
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
    dY = matrix_exp_frechet(A.val, A.dval)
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
    dY = map(d -> matrix_exp_frechet(A.val, d), A.dval)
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
            A.dval .+= matrix_exp_frechet(Aval', Ybar)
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
