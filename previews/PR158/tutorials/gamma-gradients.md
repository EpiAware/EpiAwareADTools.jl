# Differentiating a Gamma CDF and quantile

This tutorial differentiates a Gamma CDF and a Gamma quantile in the distribution parameters. It runs the same functions on every supported backend and checks each gradient against finite differences. The stock `Distributions.jl` functions do not differentiate in the Gamma shape, so the calls go through [`cdf_ad_safe`](/lib/public#EpiAwareADTools.cdf_ad_safe) and [`quantile_ad_safe`](/lib/public#EpiAwareADTools.quantile_ad_safe).

## Packages used

```julia
using EpiAwareADTools
using Distributions
using ADFixtures
import DifferentiationInterface as DI
```

`ADFixtures` is this package's registry of test backends. It loads ForwardDiff, ReverseDiff, Mooncake and Enzyme and lists them as `(; name, backend)` pairs, which is the set the gradient tests and the [AD backend comparison](/benchmarks/ad-comparison#ad-comparison) run.

```julia
backends = ADFixtures.backends()
[b.name for b in backends]
```

```
7-element Vector{String}:
 "ForwardDiff"
 "ReverseDiff (tape)"
 "ReverseDiff (compiled)"
 "Mooncake reverse"
 "Mooncake forward"
 "Enzyme reverse"
 "Enzyme forward"
```

## The functions

Both functions take the parameter vector `θ = [shape, scale]` and return a scalar. The CDF is evaluated at `x = 3.0`, and the quantile at `p = 0.75`.

```julia
cdf_fn(θ) = cdf_ad_safe(Gamma(θ[1], θ[2]), 3.0)
quantile_fn(θ) = quantile_ad_safe(Gamma(θ[1], θ[2]), 0.75)
θ = [2.0, 1.5]
cdf_fn(θ), quantile_fn(θ)
```

```
(0.5939941502901619, 4.038951793334544)
```

On plain floats the hooks agree with the stock functions.

```julia
cdf_fn(θ) ≈ cdf(Gamma(2.0, 1.5), 3.0),
    quantile_fn(θ) ≈ quantile(Gamma(2.0, 1.5), 0.75)
```

```
(true, true)
```

## A reference gradient

A central finite difference needs no AD backend, so it is an independent check.

```julia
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
```

```
([-0.2940046907040639, -0.36089408855799476], [1.8843007603130957, 2.692634528678184])
```

## Gradients on every backend

One call per backend and function. The gradient of each is a vector, `[∂/∂shape, ∂/∂scale]`.

```julia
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
```

```
7-element Vector{@NamedTuple{backend::String, cdf_gradient::Vector{Float64}, quantile_gradient::Vector{Float64}, cdf_error::Float64, quantile_error::Float64}}:
 (backend = "ForwardDiff", cdf_gradient = [-0.294005, -0.360894], quantile_gradient = [1.884301, 2.692635], cdf_error = 7.297235038450367e-11, quantile_error = 1.1858904747086285e-8)
 (backend = "ReverseDiff (tape)", cdf_gradient = [-0.294005, -0.360894], quantile_gradient = [1.884301, 2.692635], cdf_error = 7.297235038450367e-11, quantile_error = 1.1858904747086285e-8)
 (backend = "ReverseDiff (compiled)", cdf_gradient = [-0.294005, -0.360894], quantile_gradient = [1.884301, 2.692635], cdf_error = 7.297235038450367e-11, quantile_error = 1.1858904747086285e-8)
 (backend = "Mooncake reverse", cdf_gradient = [-0.294005, -0.360894], quantile_gradient = [1.884301, 2.692635], cdf_error = 7.297235038450367e-11, quantile_error = 1.1858904747086285e-8)
 (backend = "Mooncake forward", cdf_gradient = [-0.294005, -0.360894], quantile_gradient = [1.884301, 2.692635], cdf_error = 7.297235038450367e-11, quantile_error = 1.1858904747086285e-8)
 (backend = "Enzyme reverse", cdf_gradient = [-0.294005, -0.360894], quantile_gradient = [1.884301, 2.692635], cdf_error = 7.297235038450367e-11, quantile_error = 1.1858904747086285e-8)
 (backend = "Enzyme forward", cdf_gradient = [-0.294005, -0.360894], quantile_gradient = [1.884301, 2.692635], cdf_error = 7.297235038450367e-11, quantile_error = 1.1858904747086285e-8)
```

Every backend returns the same gradient, and the largest difference from the finite-difference reference is at the level of the finite-difference error itself.

```julia
maximum(r -> max(r.cdf_error, r.quantile_error), results) < 1.0e-6
```

```
true
```

## The quantile in its probability

A quantile also depends on the probability `p`. `quantile_ad_safe` differentiates in `p` as well: the derivative of the quantile is the reciprocal of the density at that quantile.

```julia
d = Gamma(2.0, 1.5)
q = quantile(d, 0.75)
dq_dp = DI.derivative(p -> quantile_ad_safe(d, p), backends[1].backend, 0.75)
dq_dp, 1 / pdf(d, q)
```

```
(8.228300920761829, 8.228300920761829)
```

## Where the hooks help

The CDF in the shape parameter is the gap the hooks fill: `SpecialFunctions.gamma_inc` leaves that derivative unimplemented. The [Gamma-CDF derivative](/tools/gamma-cdf#gamma-cdf) page describes the analytic partials that supply it. The quantile in the parameters is the second gap, because `gamma_inc_inv` carries no parameter derivative. The [AD-safe quantiles](/tools/ad-safe-hooks#quantile-hooks) section describes the two Newton steps from a non-differentiable primal quantile that supply it.
