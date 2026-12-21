module EpiAwareADToolsReverseDiffExt

import EpiAwareADTools: primal, _gamma_cdf, _gamma_logccdf, _beta_cdf,
    _skellam_cdf, _gamma_logcdf, _beta_logcdf, _beta_logccdf,
    matrix_exp, matrix_expm1, psd_sqrt
using ReverseDiff: ReverseDiff, @grad_from_chainrules, TrackedReal

# Strip a ReverseDiff `TrackedReal` to its primal value. Reading `.value` off
# the tape entry does not record an operation, so a value stripped this way
# stays a constant — exactly the intended behaviour for a non-differentiable
# hyperparameter.
primal(x::TrackedReal) = primal(ReverseDiff.value(x))

# Lift the `ChainRulesCore.rrule` defined in
# `EpiAwareADToolsChainRulesCoreExt` into ReverseDiff's gradient table.
# Without this, ReverseDiff falls back to forward-mode through `gamma_inc` (no
# `TrackedReal` method, errors) or, depending on the call site, traces through
# the function body, which is slower than the analytical rrule even when it
# works. Seven overloads cover every non-trivial tracked/untracked subset of
# the three arguments, because `@grad_from_chainrules` is signature-specific,
# not abstract.
@grad_from_chainrules _gamma_cdf(
    k::TrackedReal, θ::TrackedReal, x::TrackedReal
)
@grad_from_chainrules _gamma_cdf(k::TrackedReal, θ::TrackedReal, x::Real)
@grad_from_chainrules _gamma_cdf(k::TrackedReal, θ::Real, x::TrackedReal)
@grad_from_chainrules _gamma_cdf(k::Real, θ::TrackedReal, x::TrackedReal)
@grad_from_chainrules _gamma_cdf(k::TrackedReal, θ::Real, x::Real)
@grad_from_chainrules _gamma_cdf(k::Real, θ::TrackedReal, x::Real)
@grad_from_chainrules _gamma_cdf(k::Real, θ::Real, x::TrackedReal)

# Same lift for `_gamma_logccdf(k, θ, x) = log(Q(k, x/θ))`, the log-space
# survival companion to `_gamma_cdf`, defined in
# `EpiAwareADToolsChainRulesCoreExt`.
@grad_from_chainrules _gamma_logccdf(
    k::TrackedReal, θ::TrackedReal, x::TrackedReal
)
@grad_from_chainrules _gamma_logccdf(k::TrackedReal, θ::TrackedReal, x::Real)
@grad_from_chainrules _gamma_logccdf(k::TrackedReal, θ::Real, x::TrackedReal)
@grad_from_chainrules _gamma_logccdf(k::Real, θ::TrackedReal, x::TrackedReal)
@grad_from_chainrules _gamma_logccdf(k::TrackedReal, θ::Real, x::Real)
@grad_from_chainrules _gamma_logccdf(k::Real, θ::TrackedReal, x::Real)
@grad_from_chainrules _gamma_logccdf(k::Real, θ::Real, x::TrackedReal)

# Same lift for the log-space CDFs `_gamma_logcdf`, `_beta_logcdf` and
# `_beta_logccdf`, defined in `EpiAwareADToolsChainRulesCoreExt`: one method
# per non-trivial subset of tracked and untracked arguments.
for f in (:_gamma_logcdf, :_beta_logcdf, :_beta_logccdf),
        (A, B, C) in (
            (:TrackedReal, :TrackedReal, :TrackedReal),
            (:TrackedReal, :TrackedReal, :Real),
            (:TrackedReal, :Real, :TrackedReal),
            (:Real, :TrackedReal, :TrackedReal), (:TrackedReal, :Real, :Real),
            (:Real, :TrackedReal, :Real), (:Real, :Real, :TrackedReal),
        )

    @eval @grad_from_chainrules $f(a::$A, b::$B, x::$C)
end

# Same lift for `_beta_cdf(α, β, x) = I_x(α, β)`, defined in
# `EpiAwareADToolsChainRulesCoreExt`. Without this, ReverseDiff falls back to
# tracing `beta_inc` directly (no `TrackedReal` method, errors).
@grad_from_chainrules _beta_cdf(
    α::TrackedReal, β::TrackedReal, x::TrackedReal
)
@grad_from_chainrules _beta_cdf(α::TrackedReal, β::TrackedReal, x::Real)
@grad_from_chainrules _beta_cdf(α::TrackedReal, β::Real, x::TrackedReal)
@grad_from_chainrules _beta_cdf(α::Real, β::TrackedReal, x::TrackedReal)
@grad_from_chainrules _beta_cdf(α::TrackedReal, β::Real, x::Real)
@grad_from_chainrules _beta_cdf(α::Real, β::TrackedReal, x::Real)
@grad_from_chainrules _beta_cdf(α::Real, β::Real, x::TrackedReal)

# Same lift for `_skellam_cdf(μ1, μ2, k)`, defined in
# `EpiAwareADToolsChainRulesCoreExt`.
@grad_from_chainrules _skellam_cdf(
    μ1::TrackedReal, μ2::TrackedReal, k::Integer
)
@grad_from_chainrules _skellam_cdf(μ1::TrackedReal, μ2::Real, k::Integer)
@grad_from_chainrules _skellam_cdf(μ1::Real, μ2::TrackedReal, k::Integer)

# Record one rule call on the tape for the matrix exponentials, not the
# value-dependent scaling-and-squaring loop.
@grad_from_chainrules matrix_exp(A::ReverseDiff.TrackedArray)
@grad_from_chainrules matrix_expm1(A::ReverseDiff.TrackedArray)

# Same lift for `psd_sqrt(Σ)`, the pivoted Cholesky square root, defined in
# `EpiAwareADToolsChainRulesCoreExt`.
@grad_from_chainrules psd_sqrt(Σ::ReverseDiff.TrackedArray)

end
