# A user-facing opt-out from differentiation. It applies the strip of `primal`
# to an arbitrary function, so a caller does not thread `primal` through their
# own code by hand.

@doc """
The callable that [`nondifferentiable`](@ref) returns. Use that function, not
this type.
"""
struct _NonDifferentiable{F}
    f::F
end

function (nd::_NonDifferentiable)(args...)
    return primal(nd.f(map(primal, args)...))
end

@doc """
Hold a function out of differentiation.

`nondifferentiable(f)` returns a callable that strips every argument to its
primal with [`primal`](@ref), calls `f` on the stripped arguments, and strips
the result the same way. The call contributes zero derivative on every
supported backend, whatever `f` computes inside.

Every argument and the result must be something `primal` can strip: a `Real`, a
`Tuple` or `AbstractArray` of such, or a type with a `primal` method. Anything
else raises a `MethodError` naming the missing method. Add a `primal` method for
your own type, as [`primal_distribution`](@ref) does for a distribution's
parameters.

A struct's constructor is callable, so `nondifferentiable(QuadratureGrid)` holds
construction out of differentiation once the struct has a `primal` method. There
is no generic `primal` fallback for an arbitrary struct, because `isstructtype`
is also true for `Dict`, `Module` and function types.

Values a closure captures are held constant too. A closure over a value you
still want differentiated loses that contribution on every backend, so pass
such values as arguments.

# Arguments
- `f`: the function (or callable, including a struct's own constructor) to
  hold out of differentiation.

# Examples
```jldoctest
julia> using EpiAwareADTools: nondifferentiable

julia> window_midpoint(lo, hi) = (lo + hi) / 2;

julia> frozen_midpoint = nondifferentiable(window_midpoint);

julia> frozen_midpoint(0.0, 1.0)
0.5
```
"""
nondifferentiable(f) = _NonDifferentiable(f)
