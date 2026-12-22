# # [Differentiating a Gamma CDF and quantile](@id gamma-gradients)
#
# This tutorial differentiates a Gamma CDF and a Gamma quantile in the distribution parameters.
# The stock `Distributions.jl` functions do not differentiate in the Gamma shape, so the calls go through [`cdf_ad_safe`](@ref) and [`quantile_ad_safe`](@ref).

# ## Packages used
#
# CairoMakie and AlgebraOfGraphics are used for plotting only.

using EpiAwareADTools
using Distributions
using ForwardDiff: ForwardDiff
import DifferentiationInterface as DI
using DifferentiationInterface: AutoForwardDiff
using CairoMakie, AlgebraOfGraphics

# ## The gradient of a CDF
#
# The function takes the parameters `[shape, scale]` and a point `x`.

gamma_cdf(θ, x) = cdf_ad_safe(Gamma(θ[1], θ[2]), x)
θ = [2.0, 1.5]
cdf_gradient(x) = DI.gradient(θ -> gamma_cdf(θ, x), AutoForwardDiff(), θ)
cdf_gradient(3.0)

# A larger shape or scale makes values longer, so both derivatives are negative.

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

# ## The gradient of a quantile

gamma_quantile(θ, p) = quantile_ad_safe(Gamma(θ[1], θ[2]), p)
function quantile_gradient(p)
    return DI.gradient(θ -> gamma_quantile(θ, p), AutoForwardDiff(), θ)
end

draw_gradient(
    quantile_gradient, collect(0.01:0.01:0.99);
    xlabel = "Probability", ylabel = "Derivative of the quantile"
)

# `quantile_ad_safe` also differentiates in the probability.

DI.derivative(p -> gamma_quantile(θ, p), AutoForwardDiff(), 0.75)

# ## Every backend
#
# The same functions work with ReverseDiff, Mooncake and Enzyme.
# `ADFixtures` is the list of backends this package is tested on.
# The figure shows how far each gradient is from a central finite difference.

using ADFixtures

function central_difference(f, θ; h = 1.0e-6)
    return map(eachindex(θ)) do i
        step = [j == i ? h : 0.0 for j in eachindex(θ)]
        (f(θ .+ step) - f(θ .- step)) / 2h
    end
end

cdf_at_3(θ) = gamma_cdf(θ, 3.0)
upper_quartile(θ) = gamma_quantile(θ, 0.75)

function largest_error(f, backend)
    return maximum(abs, DI.gradient(f, backend, θ) .- central_difference(f, θ))
end

errors = [
    (backend = b.name, name, error = largest_error(f, b.backend))
        for b in ADFixtures.backends()
        for (name, f) in ("CDF" => cdf_at_3, "Quantile" => upper_quartile)
]

draw(
    data(errors) *
        mapping(
        :error => "Largest difference", :backend => "",
        color = :name => "Function"
    ) *
        visual(Scatter, markersize = 12);
    axis = (xscale = log10, limits = ((1.0e-12, 1.0e-6), nothing)),
    figure = (size = (600, 350),)
)

# The backends agree with each other, so the difference that is left is the rounding error of the finite difference.

# ## Where the hooks help
#
# `SpecialFunctions.gamma_inc` has no derivative in the shape, and `gamma_inc_inv` has none in the shape either.
# The [Gamma-CDF derivative](@ref gamma-cdf) page describes how the first is computed, and the [AD-safe quantiles](@ref quantile-hooks) section the second.
