module EpiAwareADToolsChainRulesCoreExt

using EpiAwareADTools: primal, _skellam_cdf, _skellam_cdf_value_and_partials,
    _NonDifferentiable, matrix_exp, matrix_expm1, matrix_exp_frechet,
    psd_sqrt, _psd_sqrt_pushforward, _psd_sqrt_pullback, _exp_scaled_packed,
    _exp_scaled_pullback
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
