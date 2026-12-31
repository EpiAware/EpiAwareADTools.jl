# Analytic Skellam CDF machinery (internal): exact parameter partials for
# `Distributions.cdf(::Skellam, ::Integer)` via Poisson telescoping identities,
# avoiding the `Rmath` non-central chi-square foreigncall inside AD.
#
# For `X = N1 - N2` with `N1 ~ Poisson(μ1)`, `N2 ~ Poisson(μ2)`,
# `∂/∂μ1 F(k; μ1, μ2) = -pdf(Skellam(μ1, μ2), k)` and
# `∂/∂μ2 F(k; μ1, μ2) = +pdf(Skellam(μ1, μ2), k + 1)`.
# Complement `ccdf(Skellam(μ1, μ2), k)` uses the exact symmetry
# `-X ~ Skellam(μ2, μ1)`, i.e. `_skellam_cdf(μ2, μ1, -k - 1)`, which evaluates
# the right tail directly without `1 - cdf` cancellation.

@doc """
$(TYPEDSIGNATURES)

Internal AD primitive for `cdf(Skellam(μ1, μ2), k)` with integer `k`.
"""
function _skellam_cdf(μ1::Real, μ2::Real, k::Integer)
    μ1p, μ2p = promote(float(μ1), float(μ2))
    T = typeof(μ1p)
    return convert(T, cdf(Skellam(μ1p, μ2p), k))
end

@doc """
$(TYPEDSIGNATURES)

Evaluate `cdf(Skellam(μ1, μ2), k)` and its exact partial derivatives
`(∂F/∂μ1, ∂F/∂μ2)` for integer `k`.
"""
function _skellam_cdf_value_and_partials(μ1::Real, μ2::Real, k::Integer)
    μ1p, μ2p = promote(float(μ1), float(μ2))
    T = typeof(μ1p)
    d = Skellam(μ1p, μ2p)
    val = _skellam_cdf(μ1p, μ2p, k)
    dμ1 = convert(T, -pdf(d, k))
    dμ2 = convert(T, pdf(d, k + 1))
    return val, dμ1, dμ2
end

function _skellam_step(dist::Skellam, u::Real)
    up = primal(u)
    T = float(promote_type(typeof(dist.μ1), typeof(dist.μ2)))
    isnan(up) && return nothing, convert(T, NaN)
    # Guard bounds outside signed 64-bit integer range before `floor(Int, up)`.
    (up == -Inf || up < -4.0e18) && return nothing, zero(T)
    (up == Inf || up >= 4.0e18) && return nothing, one(T)
    return floor(Int, up), zero(T)
end
