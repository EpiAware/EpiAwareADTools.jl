# Differentiating a Gamma CDF and quantile

This tutorial differentiates a Gamma CDF and a Gamma quantile in the distribution parameters. The stock `Distributions.jl` functions do not differentiate in the Gamma shape, so the calls go through [`cdf_ad_safe`](/lib/public#EpiAwareADTools.cdf_ad_safe) and [`quantile_ad_safe`](/lib/public#EpiAwareADTools.quantile_ad_safe).

## Packages used

The Gamma distribution comes from Distributions. ForwardDiff is the backend, called through DifferentiationInterface. CairoMakie and AlgebraOfGraphics draw the plots.

```julia
using EpiAwareADTools
using Distributions
using ForwardDiff: ForwardDiff
import DifferentiationInterface as DI
using DifferentiationInterface: AutoForwardDiff
using CairoMakie, AlgebraOfGraphics
```

## The gradient of a CDF

The function takes the parameters `[shape, scale]` and a point `x`.

```julia
gamma_cdf(θ, x) = cdf_ad_safe(Gamma(θ[1], θ[2]), x)
θ = [2.0, 1.5]
cdf_gradient(x) = DI.gradient(θ -> gamma_cdf(θ, x), AutoForwardDiff(), θ)
cdf_gradient(3.0)
```

```
2-element Vector{Float64}:
 -0.2940046907462307
 -0.3608940886309671
```

A larger shape or scale makes values longer, so both derivatives are negative.

```julia
function draw_gradient(gradient, xs; xlabel, ylabel)
    gradients = gradient.(xs)
    curves = (
        x = repeat(xs, 2),
        value = [first.(gradients); last.(gradients)],
        parameter = repeat(["shape", "scale"]; inner = length(xs)),
    )
    return draw(
        data(curves) *
            mapping(
            :x => xlabel, :value => ylabel,
            color = :parameter => "Parameter"
        ) *
            visual(Lines, linewidth = 2);
        figure = (size = (600, 350),)
    )
end

draw_gradient(
    cdf_gradient, collect(0.1:0.1:12.0);
    xlabel = "x", ylabel = "Derivative of the CDF"
)
```

## The gradient of a quantile

```julia
gamma_quantile(θ, p) = quantile_ad_safe(Gamma(θ[1], θ[2]), p)
function quantile_gradient(p)
    return DI.gradient(θ -> gamma_quantile(θ, p), AutoForwardDiff(), θ)
end

draw_gradient(
    quantile_gradient, collect(0.01:0.01:0.99);
    xlabel = "Probability", ylabel = "Derivative of the quantile"
)
```

`quantile_ad_safe` also differentiates in the probability.

```julia
DI.derivative(p -> gamma_quantile(θ, p), AutoForwardDiff(), 0.75)
```

```
8.228300920761829
```

## Choosing a backend

ForwardDiff, ReverseDiff, Mooncake and Enzyme are supported. To change backend, load its package and pass its type.

```julia
using DifferentiationInterface: AutoMooncake
import Mooncake

DI.gradient(θ -> gamma_cdf(θ, 3.0), AutoMooncake(), θ)
```

```
2-element Vector{Float64}:
 -0.2940046907462307
 -0.3608940886309671
```

The [AD backend comparison](/benchmarks/ad-comparison#ad-comparison) shows how fast each one is.

## Where the hooks help

In `SpecialFunctions.jl`, neither `gamma_inc` nor `gamma_inc_inv` has a derivative in the shape. The [Gamma-CDF derivative](/tools/gamma-cdf#gamma-cdf) page describes how the first is computed, and the [AD-safe quantiles](/tools/ad-safe-hooks#quantile-hooks) section the second.
