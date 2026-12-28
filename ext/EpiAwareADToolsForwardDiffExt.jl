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
using EpiAwareADTools: EpiAwareADTools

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

# Cover every combination of (k, θ, x) where at least one argument is a `Dual`,
# routing all of them to `_dual_eval`. `Dual <: Real`, so the slots typed
# `::Real` already accept a `Dual`; the seven methods below therefore overlap,
# and (as with any ForwardDiff multi-argument overload set) the overlaps need
# explicit resolvers — the three double-`Dual` methods resolve the pairwise
# intersections of the single-`Dual` methods, and the all-`Dual` method
# resolves the triple intersection.
#
# The `Dual` slots are deliberately unparametrised: a shared `{T, V, N}`
# parametrisation across slots pins the tags equal, so the resolvers do not
# dominate the mixed-tag intersections and `detect_ambiguities` flags every
# partial pair. `_dual_eval` selects the outermost tag and partial width via
# `promote_type` (respecting ForwardDiff's tag-precedence order) and peels
# only that outer tag, so nested `Dual`s (e.g. `ForwardDiff.hessian`) and mixed
# tags across arguments (e.g. nested `ForwardDiff.derivative`) both
# differentiate without tag confusion.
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


EpiAwareADTools._dual_tag(f) = typeof(ForwardDiff.Tag(f, Float64))
function EpiAwareADTools._dual(::Type{T}, v, partials::Tuple) where {T}
    return ForwardDiff.Dual{T}(v, partials...)
end
EpiAwareADTools._dual_value(x) = ForwardDiff.value(x)
EpiAwareADTools._dual_partial(x, i) = ForwardDiff.partials(x, i)

# Whether a type holds a dual number. `seen` stops the walk at a type that
# refers to itself, as a tree of arrays of itself does.
@generated _holds_dual(::Type{T}) where {T} = _has_dual(T, Any[])
function _has_dual(@nospecialize(T), seen)
    T isa Union && return _has_dual(T.a, seen) || _has_dual(T.b, seen)
    (T isa DataType && !(T in seen)) || return false
    T <: Dual && return true
    push!(seen, T)
    T <: AbstractArray && return _has_dual(eltype(T), seen)
    isconcretetype(T) || return false
    return any(F -> _has_dual(F, seen), fieldtypes(T))
end

function EpiAwareADTools._refuse_duals(::Type{T}) where {T}
    _holds_dual(T) || return nothing
    throw(
        ArgumentError(
            "Enzyme and Mooncake reverse cannot differentiate a \
             `forward_differentiated` call over ForwardDiff. Use ForwardDiff \
             over ForwardDiff for this second derivative."
        )
    )
end

end
