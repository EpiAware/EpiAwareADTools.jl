module EpiAwareADToolsForwardDiffExt

import EpiAwareADTools: primal, _skellam_cdf
using EpiAwareADTools: _skellam_cdf_value_and_partials, logcdf_ad_safe,
    logccdf_ad_safe
using Distributions: Distributions, Gamma, Beta, TDist, Erlang, InverseGamma,
    Chi, Chisq, BetaPrime, FDist
using ForwardDiff: ForwardDiff, Dual, value, partials

# Strip a ForwardDiff `Dual` to its primal value. Recurses through nested
# `Dual`s so a higher-order tag chain still reduces to the scalar value.
primal(x::Dual) = primal(value(x))

_outer_tag_width(::Type{Dual{T, V, N}}) where {T, V, N} = (T, Val(N))
_val(::Type{T}, x::Dual{T}) where {T} = value(x)
_val(::Type, x::Real) = x
_par(::Type{T}, x::Dual{T}, ::Val{N}) where {T, N} = partials(x)
function _par(::Type, x::Real, ::Val{N}) where {N}
    return ForwardDiff.Partials(ntuple(_ -> zero(x), Val(N)))
end

# Two-parameter ForwardDiff helper for `_skellam_cdf(μ1, μ2, k::Integer)`,
# peeling only the outermost tag so nested Duals remain valid.
function _skellam_dual_eval(μ1, μ2, k::Integer)
    D = promote_type(typeof(μ1), typeof(μ2))
    T, valN = _outer_tag_width(D)
    μ1v = _val(T, μ1)
    μ2v = _val(T, μ2)
    Ω, dμ1, dμ2 = _skellam_cdf_value_and_partials(μ1v, μ2v, k)
    new_partials = dμ1 * _par(T, μ1, valN) + dμ2 * _par(T, μ2, valN)
    return Dual{T}(Ω, new_partials)
end

function _skellam_cdf(μ1::Dual, μ2::Dual, k::Integer)
    return _skellam_dual_eval(μ1, μ2, k)
end
function _skellam_cdf(μ1::Dual, μ2::Real, k::Integer)
    return _skellam_dual_eval(μ1, μ2, k)
end
function _skellam_cdf(μ1::Real, μ2::Dual, k::Integer)
    return _skellam_dual_eval(μ1, μ2, k)
end

# AD-safe `logcdf`/`logccdf` for a Gamma differentiated through its shape/scale
# (or evaluation point). The stock `Distributions.logcdf(::Gamma)` routes
# through `StatsFuns._gammalogcdf`, which has no `Dual` method, so a
# `truncated(Gamma; lower)` normaliser (built eagerly at construction) breaks
# under ForwardDiff when the Gamma params carry `Dual`s. Routing through
# `logcdf_ad_safe` / `logccdf_ad_safe` (which evaluate `_gamma_cdf`, carrying
# the analytical shape/scale partials) closes that gap. Methods are added only
# for `Dual` args StatsFuns cannot handle, so the float path is untouched; the
# `Gamma{<:Dual}` method catches `Dual` params with a constant evaluation point,
# the `::Dual` evaluation-point method catches a `Dual` bound, and the
# both-`Dual` method resolves their overlap.
#
# Same gap, `Beta` side: the stock `Distributions.logcdf(::Beta)` routes
# through `beta_inc`, which has no `Dual` method either, so a
# `truncated(Beta; lower)` normaliser breaks under ForwardDiff the same way.
#
# Same gap again for a Student-t, one composition further out:
# `Distributions.logcdf(::TDist)` reaches `beta_inc` through
# `StatsFuns.tdistlogcdf`, so `truncated(TDist(ν), l, u)` — which normalises
# eagerly at construction — cannot be built at all when the degrees of freedom
# or a bound carries a `Dual`. `tdistlogcdf` is typed `(ν::T, x::T)`, so a
# `Dual` bound promotes an untouched `ν` and the break lands either way.
#
# The location-scale wrapper `μ + σ * TDist(ν)` needs no methods of its own.
# `Distributions.logcdf(::ContinuousAffineDistribution, ::Real)` standardises
# the evaluation point and delegates to the inner distribution, so a `Dual` in
# `μ` or `σ` arrives below as a `Dual` evaluation point, and a `Dual` `ν`
# arrives as a `TDist{<:Dual}`. Adding wrapper methods on top would only
# reintroduce the ambiguity with `Distributions`' own
# `logcdf(::TDist, ::Real)`.
# The wrapper's `logcdf_ad_safe` methods in `src/ad_safe.jl` are what the
# backends that never surface a wrapper type reach instead.
#
# Derived incomplete-Gamma and incomplete-Beta families: `truncated(d, l, u)`
# normalises eagerly at construction via `logcdf`/`logccdf`, so routing
# `Dual` arguments through the AD-safe hooks enables ForwardDiff through
# truncated `Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime`, and `FDist`.
for D in (
        Gamma, Beta, TDist, Erlang, InverseGamma, Chi, Chisq, BetaPrime, FDist,
    )
    @eval begin
        Distributions.logcdf(d::$D{<:Dual}, x::Real) = logcdf_ad_safe(d, x)
        Distributions.logcdf(d::$D, x::Dual) = logcdf_ad_safe(d, x)
        Distributions.logcdf(d::$D{<:Dual}, x::Dual) = logcdf_ad_safe(d, x)
        Distributions.logccdf(d::$D{<:Dual}, x::Real) = logccdf_ad_safe(d, x)
        Distributions.logccdf(d::$D, x::Dual) = logccdf_ad_safe(d, x)
        Distributions.logccdf(d::$D{<:Dual}, x::Dual) = logccdf_ad_safe(d, x)
    end
end

end
