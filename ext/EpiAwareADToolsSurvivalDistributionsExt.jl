module EpiAwareADToolsSurvivalDistributionsExt

import EpiAwareADTools: cdf_ad_safe, ccdf_ad_safe,
    logcdf_ad_safe, logccdf_ad_safe
import Distributions: logcdf
import SurvivalDistributions as SD

# AD-safe CDF family for `SurvivalDistributions.GeneralizedGamma`.
#
# A `GeneralizedGamma` holds an inner `Gamma(nu/gamma, sigma^gamma)` and defines
# `logccdf(d, t) = logccdf(d.G, t^gamma)`. The stock `logccdf(::Gamma)` reaches
# `StatsFuns._gammalogccdf`, which has no `Dual`, `TrackedReal` or Mooncake
# method, so a numeric kernel that queries the CDF of a `GeneralizedGamma` fails
# on every backend.
#
# The methods below send the inner `Gamma` through the hooks at the point
# `t^gamma`, so the family differentiates wherever the plain `Gamma` does, and
# `logccdf` keeps its accuracy far into the right tail. The `t^gamma` transform
# and the inner shape and scale are elementary, so the gradient reaches all
# three parameters. The constructor promotes its parameters into the inner
# `Gamma{T}`, so a `Dual` or tracked parameter reaches `d.G`.
#
# `SurvivalDistributions.LogLogistic` needs no routing: its `logccdf` is built
# from `log1p` and `exp`, so it differentiates through the generic fallback.
#
# Upstream target: `SurvivalDistributions.jl`, once the `Gamma` CDF is
# differentiable in its parameters there.

function _gg_cdf(d::SD.GeneralizedGamma, u::Real)
    return cdf_ad_safe(d.G, u^d.gamma)
end

function cdf_ad_safe(d::SD.GeneralizedGamma, u::Real)
    u <= 0 && return zero(float(u))
    return _gg_cdf(d, u)
end

function ccdf_ad_safe(d::SD.GeneralizedGamma, u::Real)
    u <= 0 && return one(float(u))
    return 1 - _gg_cdf(d, u)
end

function logcdf_ad_safe(d::SD.GeneralizedGamma, u::Real)
    u <= 0 && return oftype(float(u), -Inf)
    return log(_gg_cdf(d, u))
end

function logccdf_ad_safe(d::SD.GeneralizedGamma, u::Real)
    u <= 0 && return zero(float(u))
    # This uses `logccdf_ad_safe(::Gamma)` and not `log1p(-_gg_cdf(d, u))`, so
    # the log survival stays accurate far past where the CDF form underflows to
    # `-Inf`.
    return logccdf_ad_safe(d.G, u^d.gamma)
end

# The public `logcdf(::GeneralizedGamma, t)` must be AD-safe too, not only the
# hook methods above. `SurvivalDistributions` defines `logccdf` but no `logcdf`,
# so a direct call falls through to `log(cdf(d, x))` and then to its
# `cdf(GG, t) = 1 - exp(logccdf(d.G, t^gamma))`, which lands on
# `StatsFuns._gammalogccdf` and throws under every AD backend. Routing `logcdf`
# through the AD-safe helper closes that gap. `cdf`, `ccdf` and `logccdf` belong
# to `SurvivalDistributions`, and redefining them is piracy that breaks
# precompilation, so the hooks cover them.
#
# This method is additive only while upstream defines no
# `logcdf(::GeneralizedGamma, ::Real)` of its own. If it adds one, precompiling
# this extension fails with "Method overwriting is not permitted during Module
# precompilation", naming both definitions. No test can guard against that,
# because the failure comes before any test runs. Delete this method then.
logcdf(d::SD.GeneralizedGamma, t::Real) = logcdf_ad_safe(d, t)

end # module
