module EpiAwareADToolsForwardDiffExt

import EpiAwareADTools: primal, _gamma_cdf, _gamma_logccdf, _beta_cdf,
    _skellam_cdf, _gamma_logcdf, _beta_logcdf, _beta_logccdf
using EpiAwareADTools: _gamma_cdf_value_and_partials,
    _gamma_logccdf_value_and_partials, _gamma_logcdf_value_and_partials,
    _beta_logcdf_value_and_partials, _beta_logccdf_value_and_partials,
    _beta_cdf_value_and_partials, _skellam_cdf_value_and_partials,
    logcdf_ad_safe, logccdf_ad_safe
using Distributions: Distributions, Gamma, Beta, TDist, Erlang, InverseGamma,
    Chi, Chisq, BetaPrime, FDist
using ForwardDiff: ForwardDiff, Dual, value, partials

# Strip a ForwardDiff `Dual` to its primal value. Recurses through nested
# `Dual`s so a higher-order tag chain still reduces to the scalar value.
primal(x::Dual) = primal(value(x))

# Forward-mode AD via explicit `Dual` methods on `_gamma_cdf`,
# `_gamma_logccdf`, and `_beta_cdf`. ForwardDiff dispatches on `Dual` argument
# types (not via ChainRules), so the reverse-mode rule in
# `EpiAwareADToolsChainRulesCoreExt` never fires for forward-mode. Each
# Dual/Real combination of the three arguments needs its own method
# declaration; the shared `_dual_eval` helper peels only the outermost `Dual`
# tag selected by `ForwardDiff`'s tag-precedence order (`promote_type`), then
# defers to the matching `_value_and_partials` helper for the primal and
# analytical partials, the same helper the ChainRules and Enzyme extensions
# use.

_outer_tag_width(::Type{Dual{T, V, N}}) where {T, V, N} = (T, Val(N))
_val(::Type{T}, x::Dual{T}) where {T} = value(x)
_val(::Type, x::Real) = x
_par(::Type{T}, x::Dual{T}, ::Val{N}) where {T, N} = partials(x)
function _par(::Type, x::Real, ::Val{N}) where {N}
    return ForwardDiff.Partials(ntuple(_ -> zero(x), Val(N)))
end

function _dual_eval(vp::F, a, b, c) where {F}
    D = promote_type(typeof(a), typeof(b), typeof(c))
    T, valN = _outer_tag_width(D)
    av = _val(T, a)
    bv = _val(T, b)
    cv = _val(T, c)
    Ω, da, db, dc = vp(av, bv, cv)
    new_partials = da * _par(T, a, valN) + db * _par(T, b, valN) +
        dc * _par(T, c, valN)
    return Dual{T}(Ω, new_partials)
end

# Cover every combination of (k, θ, x) in which at least one argument is a
# `Dual`, routing all of them to `_dual_eval`. `Dual <: Real`, so the seven
# methods overlap. The three double-`Dual` methods resolve the pairwise overlaps
# of the single-`Dual` methods, and the all-`Dual` method resolves the triple
# overlap.
#
# The `Dual` slots are unparametrised. A shared `{T, V, N}` across slots would
# pin the tags equal, the resolvers would not dominate the mixed-tag overlaps,
# and `detect_ambiguities` would flag every partial pair. `_dual_eval` selects
# the outermost tag and partial width with `promote_type` and peels only that
# tag, so nested `Dual`s (`ForwardDiff.hessian`) and mixed tags across
# arguments differentiate correctly.
function _gamma_cdf(k::Dual, θ::Dual, x::Dual)
    return _dual_eval(_gamma_cdf_value_and_partials, k, θ, x)
end
function _gamma_cdf(k::Dual, θ::Dual, x::Real)
    return _dual_eval(_gamma_cdf_value_and_partials, k, θ, x)
end
function _gamma_cdf(k::Dual, θ::Real, x::Dual)
    return _dual_eval(_gamma_cdf_value_and_partials, k, θ, x)
end
function _gamma_cdf(k::Real, θ::Dual, x::Dual)
    return _dual_eval(_gamma_cdf_value_and_partials, k, θ, x)
end
function _gamma_cdf(k::Dual, θ::Real, x::Real)
    return _dual_eval(_gamma_cdf_value_and_partials, k, θ, x)
end
function _gamma_cdf(k::Real, θ::Dual, x::Real)
    return _dual_eval(_gamma_cdf_value_and_partials, k, θ, x)
end
function _gamma_cdf(k::Real, θ::Real, x::Dual)
    return _dual_eval(_gamma_cdf_value_and_partials, k, θ, x)
end

# The same seven-method coverage for the log-space CDFs `_gamma_logcdf`,
# `_beta_logcdf` and `_beta_logccdf`, each deferring to its
# `_value_and_partials` helper in `src/log_cdf_ad.jl`.
for (f, vp) in (
            (:_gamma_logcdf, :_gamma_logcdf_value_and_partials),
            (:_beta_logcdf, :_beta_logcdf_value_and_partials),
            (:_beta_logccdf, :_beta_logccdf_value_and_partials),
        ),
        (A, B, C) in (
            (:Dual, :Dual, :Dual), (:Dual, :Dual, :Real), (:Dual, :Real, :Dual),
            (:Real, :Dual, :Dual), (:Dual, :Real, :Real), (:Real, :Dual, :Real),
            (:Real, :Real, :Dual),
        )

    @eval $f(a::$A, b::$B, c::$C) = _dual_eval($vp, a, b, c)
end

# Same seven-method coverage for `_gamma_logccdf(k, θ, x) = log(Q(k, x/θ))`,
# deferring to `_gamma_logccdf_value_and_partials` instead of
# `_gamma_cdf_value_and_partials`.
function _gamma_logccdf(k::Dual, θ::Dual, x::Dual)
    return _dual_eval(_gamma_logccdf_value_and_partials, k, θ, x)
end
function _gamma_logccdf(k::Dual, θ::Dual, x::Real)
    return _dual_eval(_gamma_logccdf_value_and_partials, k, θ, x)
end
function _gamma_logccdf(k::Dual, θ::Real, x::Dual)
    return _dual_eval(_gamma_logccdf_value_and_partials, k, θ, x)
end
function _gamma_logccdf(k::Real, θ::Dual, x::Dual)
    return _dual_eval(_gamma_logccdf_value_and_partials, k, θ, x)
end
function _gamma_logccdf(k::Dual, θ::Real, x::Real)
    return _dual_eval(_gamma_logccdf_value_and_partials, k, θ, x)
end
function _gamma_logccdf(k::Real, θ::Dual, x::Real)
    return _dual_eval(_gamma_logccdf_value_and_partials, k, θ, x)
end
function _gamma_logccdf(k::Real, θ::Real, x::Dual)
    return _dual_eval(_gamma_logccdf_value_and_partials, k, θ, x)
end

# Same seven-method coverage for `_beta_cdf(α, β, x) = I_x(α, β)`, deferring
# to `_beta_cdf_value_and_partials` (in `src/beta_ad.jl`).
function _beta_cdf(α::Dual, β::Dual, x::Dual)
    return _dual_eval(_beta_cdf_value_and_partials, α, β, x)
end
function _beta_cdf(α::Dual, β::Dual, x::Real)
    return _dual_eval(_beta_cdf_value_and_partials, α, β, x)
end
function _beta_cdf(α::Dual, β::Real, x::Dual)
    return _dual_eval(_beta_cdf_value_and_partials, α, β, x)
end
function _beta_cdf(α::Real, β::Dual, x::Dual)
    return _dual_eval(_beta_cdf_value_and_partials, α, β, x)
end
function _beta_cdf(α::Dual, β::Real, x::Real)
    return _dual_eval(_beta_cdf_value_and_partials, α, β, x)
end
function _beta_cdf(α::Real, β::Dual, x::Real)
    return _dual_eval(_beta_cdf_value_and_partials, α, β, x)
end
function _beta_cdf(α::Real, β::Real, x::Dual)
    return _dual_eval(_beta_cdf_value_and_partials, α, β, x)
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

# AD-safe `logcdf` and `logccdf` for a `Gamma` differentiated through its shape
# and scale or its evaluation point. The stock `logcdf(::Gamma)` reaches
# `StatsFuns._gammalogcdf`, which has no `Dual` method, so the normaliser of
# `truncated(Gamma; lower)`, built at construction, fails under ForwardDiff when
# the parameters carry `Dual`s. These methods route through `logcdf_ad_safe` and
# `logccdf_ad_safe`, which use `_gamma_cdf`. They are added only for the `Dual`
# arguments that StatsFuns cannot handle, so the float path is untouched. The
# `Gamma{<:Dual}` method takes `Dual` parameters with a constant point, the
# `::Dual` method takes a `Dual` point, and the both-`Dual` method resolves
# their overlap.
#
# `Beta` has the same gap: `logcdf(::Beta)` reaches `beta_inc`, which has no
# `Dual` method.
#
# So does a Student-t, one step further out: `logcdf(::TDist)` reaches
# `beta_inc` through `StatsFuns.tdistlogcdf`, so `truncated(TDist(ν), l, u)`
# cannot be built when the degrees of freedom or a bound carries a `Dual`.
# `tdistlogcdf` is typed `(ν::T, x::T)`, so a `Dual` bound promotes an untouched
# `ν`.
#
# `μ + σ * TDist(ν)` needs no methods of its own. The stock affine `logcdf`
# standardises the point and delegates to the inner distribution, so a `Dual` in
# `μ` or `σ` arrives as a `Dual` point, and a `Dual` `ν` as a `TDist{<:Dual}`.
# Methods on the wrapper would reintroduce the ambiguity with `Distributions`'
# own `logcdf(::TDist, ::Real)`. Backends that never surface a wrapper type
# reach the `logcdf_ad_safe` methods in `src/ad_safe.jl` instead.
#
# `truncated(d, l, u)` normalises at construction through `logcdf` and
# `logccdf`, so routing `Dual` arguments through the hooks lets ForwardDiff
# differentiate truncated `Erlang`, `InverseGamma`, `Chi`, `Chisq`, `BetaPrime`
# and `FDist`.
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
