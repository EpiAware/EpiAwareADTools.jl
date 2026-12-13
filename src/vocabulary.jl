@doc """
Total probability that the event described by `d` ever occurs.

A proper distribution always produces an outcome, so the fallback returns `1.0`.
Wrapper packages add methods for types that can fail to occur, for example a
censored or competing-risk distribution whose total mass is below one.

# Arguments
- `d`: a distribution, or a wrapper around one.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> occurrence_probability(Gamma(2.0, 1.5))
1.0
```
"""
occurrence_probability(d) = 1.0

@doc """
The distribution that `d` immediately wraps.

The fallback returns `d` unchanged, so an unwrapped distribution is its own
wrapped distribution.
Methods for the `Distributions` wrappers live here: a `Truncated` returns its
`untruncated` distribution, a `Censored` its `uncensored` distribution, and a
`Product` (or a mixed-support `ProductDistribution` of univariates) the vector of
its component distributions.
Wrapper packages add a method for their own types only.

# Arguments
- `d`: a distribution, or a wrapper around one.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> get_dist(truncated(Gamma(2.0, 1.5); upper = 4.0)) == Gamma(2.0, 1.5)
true

julia> get_dist(Gamma(2.0, 1.5)) == Gamma(2.0, 1.5)
true
```
"""
get_dist(d) = d
get_dist(d::Distributions.Truncated) = d.untruncated
get_dist(d::Distributions.Censored) = d.uncensored
get_dist(d::Distributions.Product) = collect(d.v)
get_dist(d::Distributions.ProductDistribution{1, 0}) = collect(d.dists)

@doc """
The innermost base distribution beneath every wrapper of `d`.

This is the fixed point of [`get_dist`](@ref): it unwraps one layer at a time
until `get_dist` returns its argument.
When a layer unwraps to a vector of distributions, as a `Product` does, the
recursion is applied to each element and a vector is returned.
Wrapper packages only add a [`get_dist`](@ref) method for their own types.

# Arguments
- `d`: a distribution, or a wrapper around one.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> d = truncated(truncated(Gamma(2.0, 1.5); upper = 8.0); upper = 4.0);

julia> get_dist_recursive(d) == Gamma(2.0, 1.5)
true

julia> get_dist_recursive(Gamma(2.0, 1.5)) == Gamma(2.0, 1.5)
true
```
"""
function get_dist_recursive(d)
    next = get_dist(d)
    next === d && return d
    next isa AbstractVector && return map(get_dist_recursive, next)
    return get_dist_recursive(next)
end
