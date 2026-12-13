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
Wrapper packages add a method returning the field they wrap.

# Arguments
- `d`: a distribution, or a wrapper around one.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> get_dist(Gamma(2.0, 1.5)) === Gamma(2.0, 1.5)
true
```
"""
get_dist(d) = d

@doc """
The innermost base distribution beneath every wrapper of `d`.

The fallback returns `d` unchanged.
Wrapper packages add a method that unwraps one layer with [`get_dist`](@ref)
and recurses.

# Arguments
- `d`: a distribution, or a wrapper around one.

# Examples
```jldoctest
julia> using EpiAwareADTools, Distributions

julia> get_dist_recursive(Gamma(2.0, 1.5)) === Gamma(2.0, 1.5)
true
```
"""
get_dist_recursive(d) = d
