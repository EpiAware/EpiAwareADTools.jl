module EpiAwareADToolsMooncakeExt

using Distributions: AffineDistribution, Skellam, cdf, pdf
using EpiAwareADTools: primal, _gamma_cdf, _gamma_ccdf, _gamma_logccdf,
    _beta_cdf, _skellam_cdf, _NonDifferentiable, _gamma_logcdf, _beta_logcdf,
    _beta_logccdf, matrix_exp, matrix_expm1, psd_sqrt
using Mooncake: Mooncake

# Lifts the `ChainRulesCore.rrule` and `ChainRulesCore.frule` defined in
# `EpiAwareADToolsChainRulesCoreExt` into Mooncake's rule registry (default
# mode generates both reverse `rrule!!` and forward `frule!!`) for scalar
# triples of plain numbers, so callers that pass mixed concrete types (e.g.
# `_gamma_cdf(k + 1, θ, t)`, a `Float32` parameter, or `BigFloat` for
# higher-precision testing) hit the explicit rule rather than falling back to
# Mooncake tracing the function body. A dual number is not plain, so that
# Mooncake reverse over ForwardDiff traces the ForwardDiff rule instead. The
# generated `frule!!` needs the ChainRules `frule`: without it, it gets
# `nothing` and errors with `iterate(::Nothing)`.
const _Plain = Union{Integer, AbstractFloat}

Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_gamma_cdf), _Plain, _Plain, _Plain,
}

# Same lift for `_gamma_logccdf(k, θ, x) = log(Q(k, x/θ))`, the log-space
# survival companion to `_gamma_cdf`.
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_gamma_logccdf), _Plain, _Plain, _Plain,
}

# Same lift for the survival `_gamma_ccdf(k, θ, x)`.
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_gamma_ccdf), _Plain, _Plain, _Plain,
}

# Same lift for the log-space CDFs `_gamma_logcdf`, `_beta_logcdf` and
# `_beta_logccdf`.
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_gamma_logcdf), _Plain, _Plain, _Plain,
}
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_beta_logcdf), _Plain, _Plain, _Plain,
}
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_beta_logccdf), _Plain, _Plain, _Plain,
}

# Same lift for `_beta_cdf(α, β, x) = I_x(α, β)`.
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_beta_cdf), _Plain, _Plain, _Plain,
}

# Same lift for `_skellam_cdf(μ1, μ2, k)`.
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(_skellam_cdf), Real, Real, Integer,
}

# Direct Mooncake rule for `Distributions.cdf(::Skellam, ::Integer)`.
# `Mooncake.@from_chainrules` cannot construct `RData` for `Tangent{Skellam}`,
# so direct `rrule!!`/`frule!!` methods handle `Skellam` parameter tangents
# explicitly and keep stock `cdf`/`logcdf`/`ccdf`/`logccdf` working under
# Mooncake forward and reverse modes.
Mooncake.@is_primitive Mooncake.DefaultCtx Tuple{
    typeof(cdf), Skellam{<:Base.IEEEFloat}, Integer,
}

function Mooncake.rrule!!(
        ::Mooncake.CoDual{typeof(cdf)},
        d::Mooncake.CoDual{Skellam{T}},
        t::Mooncake.CoDual{I},
    ) where {T <: Base.IEEEFloat, I <: Integer}
    dp = Mooncake.primal(d)
    tp = Mooncake.primal(t)
    y = convert(T, cdf(dp, tp))
    dμ1 = convert(T, -pdf(dp, tp))
    dμ2 = convert(T, pdf(dp, tp + 1))
    function _skellam_cdf_pb!!(dy::T)
        dd = Mooncake.RData((; μ1 = dy * dμ1, μ2 = dy * dμ2))
        return Mooncake.NoRData(), dd, Mooncake.NoRData()
    end
    return Mooncake.zero_fcodual(y), _skellam_cdf_pb!!
end

function Mooncake.frule!!(
        ::Mooncake.Dual{typeof(cdf)},
        d::Mooncake.Dual{Skellam{T}},
        t::Mooncake.Dual{I},
    ) where {T <: Base.IEEEFloat, I <: Integer}
    dp = Mooncake.primal(d)
    tp = Mooncake.primal(t)
    y = convert(T, cdf(dp, tp))
    dt = Mooncake.tangent(d)
    dy = if dt isa Mooncake.NoTangent
        zero(T)
    else
        convert(
            T,
            dt.fields.μ1 * (-pdf(dp, tp)) + dt.fields.μ2 * pdf(dp, tp + 1),
        )
    end
    return Mooncake.Dual(y, dy)
end

# `primal` is a tape-strip returning a non-differentiable primal value.
# Mooncake does not lift the ChainRules `@non_differentiable primal` mark
# automatically, so without an explicit rule it traces the identity and can
# propagate a gradient a caller intends to cut. `@zero_derivative` (no mode
# argument: covers both ForwardMode and ReverseMode) registers the primitive
# and generates a zero `frule!!` and a zero `rrule!!`.
Mooncake.@zero_derivative Mooncake.DefaultCtx Tuple{typeof(primal), Real}

# `_NonDifferentiable`: the same `@zero_derivative` treatment for any
# instance of the wrapper type, whatever the wrapped function, closures
# included. A captured value's contribution is zeroed too, as on every other
# backend (see `nondifferentiable`'s docstring).
Mooncake.@zero_derivative Mooncake.DefaultCtx Tuple{
    _NonDifferentiable, Vararg,
}

# Lift the matrix exponential rules so Mooncake calls them and does not trace
# the scaling-and-squaring loop.
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(matrix_exp), Matrix{Float64},
}
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(matrix_expm1), Matrix{Float64},
}

# Same lift for `psd_sqrt(Σ)`, the Cholesky square root.
Mooncake.@from_chainrules Mooncake.DefaultCtx Tuple{
    typeof(psd_sqrt), Matrix{<:Base.IEEEFloat},
}

# An infinite end of a shifted and scaled law does not move with the scale, but
# the cotangent of `σ * Inf` is `Inf` times zero. Mooncake differentiates these
# in place of the Distributions methods.
function _affine_end(μ, σ, x)
    isfinite(x) && return μ + σ * x
    return μ + primal(σ) * x
end

Mooncake.@mooncake_overlay function Base.minimum(d::AffineDistribution)
    x = d.σ > 0 ? minimum(d.ρ) : maximum(d.ρ)
    return _affine_end(d.μ, d.σ, x)
end

Mooncake.@mooncake_overlay function Base.maximum(d::AffineDistribution)
    x = d.σ > 0 ? maximum(d.ρ) : minimum(d.ρ)
    return _affine_end(d.μ, d.σ, x)
end

end
