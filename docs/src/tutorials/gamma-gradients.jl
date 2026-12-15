# # [Differentiating a Gamma CDF and quantile](@id gamma-gradients)
#
# This tutorial differentiates a Gamma CDF and a Gamma quantile in the distribution parameters.
# It runs the same functions on every supported backend and checks each gradient against finite differences.
# The stock `Distributions.jl` functions do not differentiate in the Gamma shape, so the calls go through [`cdf_ad_safe`](@ref) and [`quantile_ad_safe`](@ref).

# ## Packages used

using EpiAwareADTools
using Distributions
using ADFixtures
import DifferentiationInterface as DI

# `ADFixtures` is this package's registry of test backends.
# It loads ForwardDiff, ReverseDiff, Mooncake and Enzyme and lists them as `(; name, backend)` pairs, which is the set the gradient tests and the [AD backend comparison](@ref ad-comparison) run.

backends = ADFixtures.backends()
[b.name for b in backends]

# ## The functions

# Both functions take the parameter vector `θ = [shape, scale]` and return a scalar.
# The CDF is evaluated at `x = 3.0`, and the quantile at `p = 0.75`.

cdf_fn(θ) = cdf_ad_safe(Gamma(θ[1], θ[2]), 3.0)
quantile_fn(θ) = quantile_ad_safe(Gamma(θ[1], θ[2]), 0.75)
θ = [2.0, 1.5]
cdf_fn(θ), quantile_fn(θ)

# On plain floats the hooks agree with the stock functions.

cdf_fn(θ) ≈ cdf(Gamma(2.0, 1.5), 3.0),
    quantile_fn(θ) ≈ quantile(Gamma(2.0, 1.5), 0.75)

# ## A reference gradient

# A central finite difference needs no AD backend, so it is an independent check.

function central_difference(f, θ; h = 1.0e-6)
    return map(eachindex(θ)) do i
        up = copy(θ)
        down = copy(θ)
        up[i] += h
        down[i] -= h
        (f(up) - f(down)) / 2h
    end
end

fd_cdf = central_difference(cdf_fn, θ)
fd_quantile = central_difference(quantile_fn, θ)
fd_cdf, fd_quantile

# ## Gradients on every backend

# One call per backend and function.
# The gradient of each is a vector, `[∂/∂shape, ∂/∂scale]`.

results = map(backends) do b
    g_cdf = DI.gradient(cdf_fn, b.backend, θ)
    g_quantile = DI.gradient(quantile_fn, b.backend, θ)
    (;
        backend = b.name,
        cdf_gradient = round.(g_cdf; digits = 6),
        quantile_gradient = round.(g_quantile; digits = 6),
        cdf_error = maximum(abs, g_cdf .- fd_cdf),
        quantile_error = maximum(abs, g_quantile .- fd_quantile),
    )
end
results

# Every backend returns the same gradient, and the largest difference from the finite-difference reference is at the level of the finite-difference error itself.

maximum(r -> max(r.cdf_error, r.quantile_error), results) < 1.0e-6

# ## The quantile in its probability

# A quantile also depends on the probability `p`.
# `quantile_ad_safe` differentiates in `p` as well: the derivative of the quantile is the reciprocal of the density at that quantile.

d = Gamma(2.0, 1.5)
q = quantile(d, 0.75)
dq_dp = DI.derivative(p -> quantile_ad_safe(d, p), backends[1].backend, 0.75)
dq_dp, 1 / pdf(d, q)

# ## Where the hooks help

# The CDF in the shape parameter is the gap the hooks fill: `SpecialFunctions.gamma_inc` leaves that derivative unimplemented.
# The [Gamma-CDF derivative](@ref gamma-cdf) page describes the analytic partials that supply it.
# The quantile in the parameters is the second gap, because `gamma_inc_inv` carries no parameter derivative.
# The [AD-safe quantiles](@ref quantile-hooks) section describes the two Newton steps from a non-differentiable primal quantile that supply it.
