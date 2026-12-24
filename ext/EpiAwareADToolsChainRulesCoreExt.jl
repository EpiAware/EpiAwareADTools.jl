module EpiAwareADToolsChainRulesCoreExt

using EpiAwareADTools: primal, _gamma_cdf, _gamma_cdf_value_and_partials,
    _gamma_logccdf, _gamma_logccdf_value_and_partials,
    _gamma_ccdf, _gamma_ccdf_value_and_partials,
    _gamma_logcdf, _gamma_logcdf_value_and_partials,
    _beta_logcdf, _beta_logcdf_value_and_partials,
    _beta_logccdf, _beta_logccdf_value_and_partials,
    _beta_cdf, _beta_cdf_value_and_partials,
    _skellam_cdf, _skellam_cdf_value_and_partials,
    _NonDifferentiable, matrix_exp, matrix_expm1, matrix_exp_frechet,
    psd_sqrt, _psd_sqrt_pushforward, _psd_sqrt_pullback,
    _exp_scaled_packed, _exp_scaled_pullback
using ChainRulesCore: ChainRulesCore, AbstractZero, NoTangent, ZeroTangent,
    unthunk

# `primal` is a tape-strip returning a non-differentiable primal value (a
# quadrature-window endpoint, a clamp location — just *where* to do something,
# carrying no gradient). Marking it `@non_differentiable` keeps reverse-mode AD
# — and Mooncake, which lifts ChainRules rules — from tracing through it.
ChainRulesCore.@non_differentiable primal(::Any)

# `_NonDifferentiable` applies the same discipline to an arbitrary user
# function. Its body already strips both its arguments and its result via
# `primal`, so this marking is defence-in-depth for a ChainRules-consuming
# context beyond the backends this package tests directly.
ChainRulesCore.@non_differentiable (nd::_NonDifferentiable)(args...)

# An integer argument has no tangent, and Mooncake rejects a number for one.
_partial(::Integer, ∂) = NoTangent()
_partial(::Real, ∂) = ∂

# Reverse- and forward-mode rules for `_gamma_cdf(k, θ, x) = P(k, x/θ)`. The
# analytical partials live in `_gamma_cdf_value_and_partials` (in
# `src/gamma_ad.jl`) so the ForwardDiff Dual path and the direct Enzyme rule
# share the same formulas. Only the k-partial is non-trivial — that's the term
# SpecialFunctions' own ChainRule leaves as `@not_implemented`; see
# `_grad_p_a_series` for the series form (Moore 1982 AS 187, the same
# construction Stan and JAX use).
function ChainRulesCore.rrule(::typeof(_gamma_cdf), k::Real, θ::Real, x::Real)
    Ω, dk, dθ, dx = _gamma_cdf_value_and_partials(k, θ, x)
    function _gamma_cdf_pullback(ȳ)
        return (
            NoTangent(),
            _partial(k, dk * ȳ),
            _partial(θ, dθ * ȳ),
            _partial(x, dx * ȳ),
        )
    end
    return Ω, _gamma_cdf_pullback
end

# Forward-mode rule, used by Mooncake's forward mode via the `@from_chainrules`
# lift in `EpiAwareADToolsMooncakeExt` (ForwardDiff dispatches on `Dual` types
# directly, so it never reaches here). Without this, Mooncake's forward lift
# calls `ChainRulesCore.frule`, which returns `nothing` for an undefined rule
# and trips `iterate(::Nothing)`.
function ChainRulesCore.frule(
        (_, Δk, Δθ, Δx), ::typeof(_gamma_cdf), k::Real, θ::Real, x::Real
    )
    Ω, dk, dθ, dx = _gamma_cdf_value_and_partials(k, θ, x)
    return Ω, dk * Δk + dθ * Δθ + dx * Δx
end

# Reverse- and forward-mode rules for the survival `_gamma_ccdf(k, θ, x)`.
function ChainRulesCore.rrule(
        ::typeof(_gamma_ccdf), k::Real, θ::Real, x::Real
    )
    Ω, dk, dθ, dx = _gamma_ccdf_value_and_partials(k, θ, x)
    function _gamma_ccdf_pullback(ȳ)
        return (
            NoTangent(),
            _partial(k, dk * ȳ),
            _partial(θ, dθ * ȳ),
            _partial(x, dx * ȳ),
        )
    end
    return Ω, _gamma_ccdf_pullback
end

function ChainRulesCore.frule(
        (_, Δk, Δθ, Δx), ::typeof(_gamma_ccdf), k::Real, θ::Real, x::Real
    )
    Ω, dk, dθ, dx = _gamma_ccdf_value_and_partials(k, θ, x)
    return Ω, dk * Δk + dθ * Δθ + dx * Δx
end

# Reverse- and forward-mode rules for `_gamma_logccdf(k, θ, x) =
# log(Q(k, x/θ))`, the log-space survival companion to `_gamma_cdf`. The
# analytical partials live in `_gamma_logccdf_value_and_partials` (in
# `src/gamma_ad.jl`), which divides by an accurately computed `Q` rather than
# a literal `1 - P`.
function ChainRulesCore.rrule(
        ::typeof(_gamma_logccdf), k::Real, θ::Real, x::Real
    )
    Ω, dk, dθ, dx = _gamma_logccdf_value_and_partials(k, θ, x)
    function _gamma_logccdf_pullback(ȳ)
        return (
            NoTangent(),
            _partial(k, dk * ȳ),
            _partial(θ, dθ * ȳ),
            _partial(x, dx * ȳ),
        )
    end
    return Ω, _gamma_logccdf_pullback
end

function ChainRulesCore.frule(
        (_, Δk, Δθ, Δx), ::typeof(_gamma_logccdf),
        k::Real, θ::Real, x::Real
    )
    Ω, dk, dθ, dx = _gamma_logccdf_value_and_partials(k, θ, x)
    return Ω, dk * Δk + dθ * Δθ + dx * Δx
end

# Reverse- and forward-mode rules for the log-space CDFs `_gamma_logcdf`,
# `_beta_logcdf` and `_beta_logccdf`, which stay finite where the probability
# underflows. Each takes its partials from the matching
# `_value_and_partials` helper in `src/log_cdf_ad.jl`.
for (f, vp) in (
        (:_gamma_logcdf, :_gamma_logcdf_value_and_partials),
        (:_beta_logcdf, :_beta_logcdf_value_and_partials),
        (:_beta_logccdf, :_beta_logccdf_value_and_partials),
    )
    @eval begin
        function ChainRulesCore.rrule(::typeof($f), a::Real, b::Real, x::Real)
            Ω, da, db, dx = $vp(a, b, x)
            function _log_cdf_pullback(ȳ)
                return (
                    NoTangent(), _partial(a, da * ȳ), _partial(b, db * ȳ),
                    _partial(x, dx * ȳ),
                )
            end
            return Ω, _log_cdf_pullback
        end
        function ChainRulesCore.frule(
                (_, Δa, Δb, Δx), ::typeof($f), a::Real, b::Real, x::Real
            )
            Ω, da, db, dx = $vp(a, b, x)
            return Ω, da * Δa + db * Δb + dx * Δx
        end
    end
end

# Reverse- and forward-mode rules for `_beta_cdf(α, β, x) = I_x(α, β)`. The
# analytical partials live in `_beta_cdf_value_and_partials` (in
# `src/beta_ad.jl`) so the ForwardDiff Dual path and the direct Enzyme rule
# share the same formulas. The α/β-partials are the terms `beta_inc`'s own
# `ChainRule` leaves unimplemented; see `_rib_value_and_partials` for the
# continued-fraction form (Boik & Robinson-Cox 1998).
function ChainRulesCore.rrule(::typeof(_beta_cdf), α::Real, β::Real, x::Real)
    Ω, dα, dβ, dx = _beta_cdf_value_and_partials(α, β, x)
    function _beta_cdf_pullback(ȳ)
        return (
            NoTangent(),
            _partial(α, dα * ȳ),
            _partial(β, dβ * ȳ),
            _partial(x, dx * ȳ),
        )
    end
    return Ω, _beta_cdf_pullback
end

function ChainRulesCore.frule(
        (_, Δα, Δβ, Δx), ::typeof(_beta_cdf), α::Real, β::Real, x::Real
    )
    Ω, dα, dβ, dx = _beta_cdf_value_and_partials(α, β, x)
    return Ω, dα * Δα + dβ * Δβ + dx * Δx
end

# Reverse- and forward-mode rules for `_skellam_cdf(μ1, μ2, k)` using exact
# Poisson telescoping partials; `k::Integer` is discrete and always unperturbed.
function ChainRulesCore.rrule(
        ::typeof(_skellam_cdf), μ1::Real, μ2::Real, k::Integer
    )
    Ω, dμ1, dμ2 = _skellam_cdf_value_and_partials(μ1, μ2, k)
    function _skellam_cdf_pullback(ȳ)
        return (
            NoTangent(),
            _partial(μ1, dμ1 * ȳ),
            _partial(μ2, dμ2 * ȳ),
            NoTangent(),
        )
    end
    return Ω, _skellam_cdf_pullback
end

function ChainRulesCore.frule(
        (_, Δμ1, Δμ2, _), ::typeof(_skellam_cdf),
        μ1::Real, μ2::Real, k::Integer
    )
    Ω, dμ1, dμ2 = _skellam_cdf_value_and_partials(μ1, μ2, k)
    return Ω, dμ1 * Δμ1 + dμ2 * Δμ2
end

# Rules for `psd_sqrt(Σ)`, the pivoted Cholesky square root, with the pivot
# order and rank of the primal held fixed; the formulas live in
# `src/psd_sqrt.jl`.
function ChainRulesCore.rrule(::typeof(psd_sqrt), Σ::AbstractMatrix)
    S = psd_sqrt(Σ)
    function _psd_sqrt_pb(S̄)
        return (NoTangent(), _psd_sqrt_pullback(Σ, unthunk(S̄)))
    end
    return S, _psd_sqrt_pb
end

function ChainRulesCore.frule(
        (_, ΔΣ), ::typeof(psd_sqrt), Σ::AbstractMatrix
    )
    return psd_sqrt(Σ), _psd_sqrt_pushforward(Σ, unthunk(ΔΣ))

end

function ChainRulesCore.rrule(
        ::typeof(_exp_scaled_packed), A::AbstractMatrix{<:Real}
    )
    y = _exp_scaled_packed(A)
    function pullback(ybar)
        ȳ = unthunk(ybar)
        ȳ isa AbstractZero && return (NoTangent(), ZeroTangent())
        n = size(A, 1)
        E = reshape(y[1:(n^2)], n, n)
        Ē = reshape(ȳ[1:(n^2)], n, n)
        return (NoTangent(), _exp_scaled_pullback(A, E, y[end], Ē, ȳ[end]))
    end
    return y, pullback
end

# `matrix_expm1(A) = matrix_exp(A) - I` has the same derivative as
# `matrix_exp(A)`. Both rules differentiate the exponential itself through the
# Frechet derivative, not the value-dependent scaling-and-squaring loop.
for f in (:matrix_exp, :matrix_expm1)
    @eval begin
        function ChainRulesCore.rrule(::typeof($f), A::AbstractMatrix{<:Real})
            Y = $f(A)
            function pullback(Ybar)
                Ȳ = unthunk(Ybar)
                Ȳ isa AbstractZero && return (NoTangent(), ZeroTangent())
                return (NoTangent(), matrix_exp_frechet(A', Ȳ))
            end
            return Y, pullback
        end

        function ChainRulesCore.frule(
                (_, dA)::Tuple{Any, Any}, ::typeof($f),
                A::AbstractMatrix{<:Real}
            )
            dĀ = unthunk(dA)
            dĀ isa AbstractZero && return $f(A), ZeroTangent()
            return $f(A), matrix_exp_frechet(A, dĀ)
        end
    end
end

end
