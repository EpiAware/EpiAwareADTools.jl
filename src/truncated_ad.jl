@doc """
AD-safe `truncated(dist, lower, upper)`.

The `Distributions` constructor stores the boundary CDFs of the truncation
eagerly, so a bound at the edge of the support evaluates the CDF there. Under an
AD backend that evaluation can return `NaN` partials, for example
`Exponential` at `lower = 0` or `LogNormal` at `upper = Inf`, and every later
density, CDF or quantile of the truncated distribution inherits them.

`truncated_ad_safe` drops a bound that is at or beyond the support edge, since
the CDF there is exactly `0` or `1` and carries no derivative, and builds the
truncation from the remaining bound with the stock `truncated`. A bound strictly
inside the support goes through the stock constructor unchanged. The result is
a `Distributions.Truncated`, so its `logpdf`, `cdf` and `quantile` are the
stock methods.

The result type follows the data, as it does for `truncated(dist, nothing,
nothing)`: with both bounds dropped the result is `dist` itself, and with one
dropped it is a one-sided `Truncated`. A bound exactly at the support edge is
treated as absent, so its derivative is `0`. That is the derivative from outside
the support. For a density that is positive at the edge, such as a `Uniform`,
the derivative from inside is not `0`; differentiate in a bound strictly inside
the support if you need it.

# Arguments
- `dist`: the distribution to truncate.
- `lower`: the lower bound, or `nothing` for none.
- `upper`: the upper bound, or `nothing` for none.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> d = truncated_ad_safe(Exponential(2.0); lower = 0.0, upper = 5.0);

julia> d.upper, d.lower === nothing
(5.0, true)

julia> truncated_ad_safe(Exponential(2.0); lower = 0.0) === Exponential(2.0)
true
```
"""
function truncated_ad_safe(
        dist::UnivariateDistribution, lower::Union{Real, Nothing},
        upper::Union{Real, Nothing}
    )
    if !isnothing(lower) && !isnothing(upper) &&
            !(primal(lower) <= primal(upper))
        throw(
            ArgumentError(
                "the lower bound must be less or equal than the upper bound"
            )
        )
    end
    lo = _bound_inside(lower, minimum(dist), <=)
    hi = _bound_inside(upper, maximum(dist), >=)
    return truncated(dist, lo, hi)
end

function truncated_ad_safe(
        dist::UnivariateDistribution; lower::Union{Real, Nothing} = nothing,
        upper::Union{Real, Nothing} = nothing
    )
    return truncated_ad_safe(dist, lower, upper)
end

# `nothing` for an absent bound, or one at or beyond the support edge `edge`
# (compared on the primal value, so an AD wrapper does not affect the choice);
# otherwise the bound itself.
@inline _bound_inside(::Nothing, edge, _) = nothing
@inline _bound_inside(bound::Real, edge, outside) =
    outside(primal(bound), edge) ? nothing : bound
